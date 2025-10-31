// Edge Function: fundamentals-ingest
// Upserts PE/PB/MarketCap fundamentals for given stock codes
// Sources: manual payload and Tushare Pro (api.tushare.pro)
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const TUSHARE_TOKEN_ENV = Deno.env.get("TUSHARE_TOKEN") || undefined;
const supabase = createClient(supabaseUrl, serviceKey);

function digitsOnly(code: string): string { return String(code).replace(/\D/g, ""); }
function toTsCode(input: string): string {
  const s = String(input).trim();
  if (s.includes(".")) return s.toUpperCase();
  if (s.includes(",")) { const [mkt, code] = s.split(","); return `${code}.${mkt.toUpperCase()}`; }
  const prefix = /^6/.test(s) ? "SH" : "SZ"; return `${s}.${prefix}`;
}

async function fetchTushareDailyBasic(tsCode: string, token: string): Promise<{ pe?: number; pb?: number; marketCap?: number }>{
  const today = new Date();
  const fmt = (d: Date) => `${d.getFullYear()}${String(d.getMonth()+1).padStart(2,'0')}${String(d.getDate()).padStart(2,'0')}`;
  const start = new Date(today.getTime() - 60 * 24 * 3600 * 1000); // 近两个月以取最近交易日
  const body = { api_name: "daily_basic", token, params: { ts_code: tsCode, start_date: fmt(start), end_date: fmt(today) }, fields: "ts_code,trade_date,pe,pb,total_mv" };
  const res = await fetch("https://api.tushare.pro", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
  const json = await res.json();
  if (!json || json.code !== 0 || !json.data) return {};
  const fields: string[] = json.data.fields || [];
  const items: any[] = json.data.items || [];
  if (!items.length) return {};
  const idxPe = fields.indexOf("pe");
  const idxPb = fields.indexOf("pb");
  const idxMv = fields.indexOf("total_mv"); // 单位：亿元
  const idxDate = fields.indexOf("trade_date");
  items.sort((a,b) => String(b[idxDate]).localeCompare(String(a[idxDate])));
  const latest = items[0];
  const pe = Number(latest[idxPe]);
  const pb = Number(latest[idxPb]);
  const totalMvYi = Number(latest[idxMv]);
  const marketCap = Number.isNaN(totalMvYi) ? undefined : Math.round(totalMvYi * 1e8); // 转为元
  return {
    pe: Number.isNaN(pe) ? undefined : Number(pe.toFixed(2)),
    pb: Number.isNaN(pb) ? undefined : Number(pb.toFixed(2)),
    marketCap
  };
}

serve(async (req) => {
  try {
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method Not Allowed" }), { status: 405 });
    }
    const payload = await req.json().catch(() => ({}));
    const source = (payload.source || payload.s || "manual").toLowerCase();

    if (source === "tushare") {
      const token = payload.token || TUSHARE_TOKEN_ENV;
      const codesRaw = Array.isArray(payload.codes) ? payload.codes : String(payload.codes || '').split(/[\s,]+/).filter(Boolean);
      if (!token) return new Response(JSON.stringify({ error: "missing Tushare token" }), { status: 400 });
      if (!codesRaw.length) return new Response(JSON.stringify({ error: "missing codes" }), { status: 400 });

      let upserted = 0; const errors: Record<string,string> = {};
      for (const code of codesRaw) {
        const digits = digitsOnly(code);
        const { data: stock } = await supabase
          .from("stock_stocks")
          .select("id, stock_code")
          .eq("stock_code", digits)
          .maybeSingle();
        if (!stock?.id) { errors[digits] = "stock not found"; continue; }

        const tsCode = toTsCode(code);
        const basic = await fetchTushareDailyBasic(tsCode, token);
        if (!basic.pe && !basic.pb && !basic.marketCap) { errors[digits] = "no basic data"; continue; }

        const { error } = await supabase
          .from("stock_fundamentals")
          .upsert({ stock_id: stock.id, pe_ratio: basic.pe ?? null, pb_ratio: basic.pb ?? null, market_cap: basic.marketCap ?? null }, { onConflict: "stock_id" });
        if (error) { errors[digits] = String(error.message ?? error); continue; }
        upserted++;
      }

      return new Response(JSON.stringify({ upserted, total: codesRaw.length, source, errors }), { headers: { "Content-Type": "application/json" }, status: 200 });
    }

    // manual payload fallback: { items: [{ stockCode, pe, pb, marketCap, eps }] }
    const items = Array.isArray(payload.items) ? payload.items : [];
    if (!items.length) {
      return new Response(JSON.stringify({ upserted: 0, message: "No items" }), { status: 200 });
    }

    let upserted = 0;
    for (const it of items) {
      const stockCode = String(it.stockCode ?? "").trim();
      if (!stockCode) continue;

      const { data: stock } = await supabase
        .from("stock_stocks")
        .select("id")
        .eq("stock_code", stockCode)
        .maybeSingle();
      if (!stock?.id) continue;

      const { error } = await supabase
        .from("stock_fundamentals")
        .upsert({ stock_id: stock.id, pe_ratio: it.pe ?? null, pb_ratio: it.pb ?? null, market_cap: it.marketCap ?? null, eps: it.eps ?? null }, { onConflict: "stock_id" });
      if (!error) upserted++;
    }

    return new Response(JSON.stringify({ upserted, total: items.length, source: "manual" }), { headers: { "Content-Type": "application/json" }, status: 200 });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});