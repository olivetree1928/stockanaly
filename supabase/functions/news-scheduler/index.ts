// Edge Function: news-scheduler
// Purpose: Periodically trigger news ingestion via Tushare announcements for configured stock codes
// Reads codes from env NEWS_SCHEDULE_CODES or request payload; proxies to news-ingest
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const TUSHARE_TOKEN_ENV = Deno.env.get("TUSHARE_TOKEN") || undefined;
const NEWS_SCHEDULE_CODES = Deno.env.get("NEWS_SCHEDULE_CODES") || "";

function functionsBaseUrl(): string {
  const u = new URL(supabaseUrl);
  const host = u.host.replace(".supabase.co", ".functions.supabase.co");
  return `${u.protocol}//${host}`;
}

serve(async (req) => {
  try {
    const payload = await req.json().catch(() => ({}));
    const rawCodes = Array.isArray(payload.codes)
      ? payload.codes
      : String(payload.codes || NEWS_SCHEDULE_CODES)
          .split(/[\s,]+/)
          .filter(Boolean);
    const token = payload.token || TUSHARE_TOKEN_ENV;
    const start_date = payload.start_date; // optional YYYYMMDD
    const end_date = payload.end_date;     // optional YYYYMMDD

    if (!rawCodes.length) {
      return new Response(JSON.stringify({ error: "missing codes (payload.codes or NEWS_SCHEDULE_CODES)" }), { status: 400 });
    }
    if (!token) {
      return new Response(JSON.stringify({ error: "missing Tushare token (payload.token or TUSHARE_TOKEN)" }), { status: 400 });
    }

    const url = `${functionsBaseUrl()}/news-ingest`;
    const body = { source: "tushare", codes: rawCodes, token, start_date, end_date };

    const resp = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${serviceKey}`,
      },
      body: JSON.stringify(body),
    });

    const text = await resp.text();
    // Pass through response from news-ingest
    return new Response(text, {
      status: resp.status,
      headers: { "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});