// Edge Function: news-ingest
// Inserts news articles and sentiment for given stock codes
// Sources: manual payload and Tushare Pro announcements (anns)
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

function heuristicsSentiment(title: string): { label: string; score: number } {
  const t = (title || '').toLowerCase();
  const pos = ['回购','分红','增持','中标','签约','增长','高增','获批','通过','产能提升'];
  const neg = ['减持','亏损','下滑','暂停','停牌','违规','终止','失败','撤回'];
  if (pos.some(k => t.includes(k))) return { label: 'positive', score: 0.7 };
  if (neg.some(k => t.includes(k))) return { label: 'negative', score: 0.3 };
  return { label: 'neutral', score: 0.5 };
}

async function fetchTushareAnnouncements(tsCode: string, token: string, start?: string, end?: string): Promise<Array<{ title: string; url?: string; date: string }>>{
  const today = new Date();
  const fmt = (d: Date) => `${d.getFullYear()}${String(d.getMonth()+1).padStart(2,'0')}${String(d.getDate()).padStart(2,'0')}`;
  const startDate = start || fmt(new Date(today.getTime() - 15 * 24 * 3600 * 1000));
  const endDate = end || fmt(today);
  const body = { api_name: 'anns', token, params: { ts_code: tsCode, start_date: startDate, end_date: endDate }, fields: 'ts_code,ann_date,ann_title,ann_url' };
  const res = await fetch('https://api.tushare.pro', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  const json = await res.json();
  if (!json || json.code !== 0 || !json.data) return [];
  const fields: string[] = json.data.fields || [];
  const items: any[] = json.data.items || [];
  const idxDate = fields.indexOf('ann_date');
  const idxTitle = fields.indexOf('ann_title');
  const idxUrl = fields.indexOf('ann_url');
  return items.map(r => ({ title: String(r[idxTitle] || ''), url: r[idxUrl] || undefined, date: String(r[idxDate] || fmt(today)) }));
}

serve(async (req) => {
  try {
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method Not Allowed" }), { status: 405 });
    }
    const payload = await req.json().catch(() => ({}));
    const source = (payload.source || payload.s || 'manual').toLowerCase();

    if (source === 'tushare') {
      const token = payload.token || TUSHARE_TOKEN_ENV;
      const codesRaw = Array.isArray(payload.codes) ? payload.codes : String(payload.codes || '').split(/[\s,]+/).filter(Boolean);
      if (!token) return new Response(JSON.stringify({ error: 'missing Tushare token' }), { status: 400 });
      if (!codesRaw.length) return new Response(JSON.stringify({ error: 'missing codes' }), { status: 400 });

      let inserted = 0; const errors: Record<string,string> = {};
      for (const code of codesRaw) {
        const digits = digitsOnly(code);
        const { data: stock } = await supabase
          .from('stock_stocks')
          .select('id, stock_code')
          .eq('stock_code', digits)
          .maybeSingle();
        if (!stock?.id) { errors[digits] = 'stock not found'; continue; }

        const tsCode = toTsCode(code);
        const anns = await fetchTushareAnnouncements(tsCode, token, payload.start_date, payload.end_date);
        if (!anns.length) { errors[digits] = 'no announcements'; continue; }

        for (const a of anns.slice(0, 8)) { // 限制最多 8 条，避免爆量
          const dt = a.date;
          const iso = `${dt.slice(0,4)}-${dt.slice(4,6)}-${dt.slice(6,8)}T08:00:00+08:00`;
          const senti = heuristicsSentiment(a.title);
          const { error } = await supabase
            .from('news_articles')
            .insert({
              stock_id: stock.id,
              source: 'tushare_anns',
              headline: a.title,
              content: null,
              url: a.url ?? null,
              published_at: iso,
              sentiment: senti.label,
              sentiment_score: senti.score,
            });
          if (!error) inserted++; else errors[digits] = String(error.message ?? error);
        }
      }
      return new Response(JSON.stringify({ inserted, totalCodes: codesRaw.length, source: 'tushare_anns', errors }), { headers: { 'Content-Type': 'application/json' }, status: 200 });
    }

    // manual fallback: payload.articles
    const articles = Array.isArray(payload.articles) ? payload.articles : [];
    if (!articles.length) {
      return new Response(JSON.stringify({ inserted: 0, message: "No articles" }), { status: 200 });
    }

    let inserted = 0;
    for (const a of articles) {
      const stockCode = a.stockCode ? String(a.stockCode).trim() : null;
      let stock_id: string | null = null;
      if (stockCode) {
        const { data: stock } = await supabase
          .from("stock_stocks")
          .select("id")
          .eq("stock_code", stockCode)
          .maybeSingle();
        stock_id = stock?.id ?? null;
      }

      const { error } = await supabase
        .from("news_articles")
        .insert({
          stock_id,
          source: a.source ?? null,
          headline: a.headline,
          content: a.content ?? null,
          url: a.url ?? null,
          published_at: a.publishedAt ?? new Date().toISOString(),
          sentiment: a.sentiment ?? null,
          sentiment_score: a.sentimentScore ?? null,
        });
      if (!error) inserted++;
    }

    return new Response(JSON.stringify({ inserted, source: 'manual' }), { status: 200 });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});