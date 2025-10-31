// Edge Function: market-data-ingest
// Fetches real market quotes and inserts price ticks to trigger analysis
// Sources: Tencent quote API (qt.gtimg.cn) and Tushare Pro (api.tushare.pro)
// Runtime: Deno

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const TUSHARE_TOKEN_ENV = Deno.env.get("TUSHARE_TOKEN") || undefined;
const supabase = createClient(SUPABASE_URL, SERVICE_KEY);

function marketPrefix(code: string) {
  // 简单映射：6xxxx -> 上交所(sh)，0/2/3xxxx -> 深交所(sz)
  if (/^6/.test(code)) return "sh";
  return "sz";
}

function toTsCode(input: string): string {
  // 支持三种输入："SZ,300750" / "300750" / "300750.SZ"
  const s = String(input).trim();
  if (s.includes(".")) return s.toUpperCase();
  if (s.includes(",")) {
    const [mkt, code] = s.split(",");
    return `${code}.${mkt.toUpperCase()}`;
  }
  const prefix = /^6/.test(s) ? "SH" : "SZ";
  return `${s}.${prefix}`;
}

function digitsOnly(code: string): string {
  return String(code).replace(/\D/g, "");
}

async function fetchTencentQuote(marketCode: string): Promise<{ price: number | null; time?: string }>{
  const url = `https://qt.gtimg.cn/q=${marketCode}`;
  const res = await fetch(url, { headers: { "User-Agent": "Mozilla/5.0" } });
  const txt = await res.text();
  // 格式示例：v_sz300750="51~宁德时代~300750~388.77~398.28~388.80~...";
  const m = txt.match(/v_\w+\s*=\s*"([^"]+)"/);
  if (!m) return { price: null };
  const parts = m[1].split("~");
  // 兼容性解析：常见现价在索引3（若为空尝试4/5）
  const priceFields = [3, 4, 5, 1];
  let price: number | null = null;
  for (const idx of priceFields) {
    const p = Number(parts[idx]);
    if (!Number.isNaN(p) && p > 0) { price = Number(p.toFixed(2)); break; }
  }
  return { price, time: parts[30] || undefined };
}

async function fetchTushareDailyLatest(tsCode: string, token: string): Promise<{ price: number | null; volume?: number; time?: string }>{
  // 使用 daily 接口获取最近交易日的收盘价与成交量（vol 单位为手）
  const today = new Date();
  const fmt = (d: Date) => `${d.getFullYear()}${String(d.getMonth()+1).padStart(2,'0')}${String(d.getDate()).padStart(2,'0')}`;
  const start = new Date(today.getTime() - 8 * 24 * 3600 * 1000); // 近 8 天以获取最近交易日
  const body = {
    api_name: "daily",
    token,
    params: { ts_code: tsCode, start_date: fmt(start), end_date: fmt(today) },
    fields: "ts_code,trade_date,close,vol"
  };
  const res = await fetch("https://api.tushare.pro", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body)
  });
  const json = await res.json();
  if (!json || json.code !== 0 || !json.data) {
    return { price: null };
  }
  const fields: string[] = json.data.fields || [];
  const items: any[] = json.data.items || [];
  if (!items.length) return { price: null };
  const idxClose = fields.indexOf("close");
  const idxVol = fields.indexOf("vol");
  const idxDate = fields.indexOf("trade_date");
  // 取最新一条（最大 trade_date）
  items.sort((a,b) => String(b[idxDate]).localeCompare(String(a[idxDate])));
  const latest = items[0];
  const close = Number(latest[idxClose]);
  const volHands = Number(latest[idxVol] ?? 0);
  const tradeDate = String(latest[idxDate]);
  if (Number.isNaN(close) || close <= 0) return { price: null };
  const volumeShares = Number.isNaN(volHands) ? 0 : Math.round(volHands * 100);
  // 转成 ISO 日期字符串（无具体时间，使用当日 15:00）
  const isoTime = `${tradeDate.slice(0,4)}-${tradeDate.slice(4,6)}-${tradeDate.slice(6,8)}T15:00:00+08:00`;
  return { price: Number(close.toFixed(2)), volume: volumeShares, time: isoTime };
}

serve(async (req) => {
  try {
    if (req.method !== "POST" && req.method !== "GET") {
      return new Response(JSON.stringify({ error: "Method Not Allowed" }), { status: 405 });
    }

    // payload: { source?: 'tencent'|'tushare', codes?: string[], token?: string }
    const payload = req.method === "GET" ? Object.fromEntries(new URL(req.url).searchParams.entries()) : await req.json().catch(() => ({}));
    const source = (payload.source || payload.s || "tencent").toLowerCase();
    const token = payload.token || TUSHARE_TOKEN_ENV; // 仅用于 tushare

    let codes: string[] = [];
    const parseCodes = (v: any) => {
      if (!v) return [];
      if (Array.isArray(v)) return v.map(String);
      return String(v).split(/[,\s]+/).filter(Boolean);
    };
    codes = parseCodes(payload.codes || payload.c || (req.method === "GET" ? new URL(req.url).searchParams.get("codes") : null));

    if (!codes.length) {
      // fallback: top 50 by selection – here we simply use all stocks in table (capped)
      const { data: stocks } = await supabase
        .from("stock_stocks")
        .select("stock_code")
        .limit(50);
      codes = (stocks || []).map(s => s.stock_code);
    }

    let inserted = 0;
    const errors: Record<string,string> = {};

    for (const codeRaw of codes) {
      const codeDigits = digitsOnly(codeRaw);
      const { data: st } = await supabase
        .from("stock_stocks")
        .select("id, stock_code")
        .eq("stock_code", codeDigits)
        .maybeSingle();
      if (!st?.id) { errors[codeDigits] = "stock not found"; continue; }

      let price: number | null = null;
      let volume = 0;
      if (source === "tushare") {
        if (!token) { errors[codeDigits] = "missing Tushare token"; continue; }
        const tsCode = toTsCode(codeRaw);
        const res = await fetchTushareDailyLatest(tsCode, token);
        price = res.price; volume = res.volume ?? 0;
      } else {
        const prefix = marketPrefix(codeDigits);
        const { price: p } = await fetchTencentQuote(`${prefix}${codeDigits}`);
        price = p; volume = 0;
      }

      if (!price || price <= 0) { errors[codeDigits] = "quote price missing"; continue; }

      const { error } = await supabase
        .from("stock_price_ticks")
        .insert({ stock_id: st.id, price, volume });
      if (error) { errors[codeDigits] = String(error.message ?? error); continue; }
      inserted++;
    }

    return new Response(JSON.stringify({ inserted, total: codes.length, source, errors }), {
      headers: { "Content-Type": "application/json" },
      status: 200,
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});