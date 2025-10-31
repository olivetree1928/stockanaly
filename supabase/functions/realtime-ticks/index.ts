// Supabase Edge Function: realtime-ticks
// Purpose: Insert realtime price ticks for selected or all stocks, triggering analysis pipeline
// Runtime: Deno

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL');
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
  console.error('Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY');
}

const supabase = createClient(SUPABASE_URL!, SUPABASE_SERVICE_ROLE_KEY!);

function driftPrice(base: number) {
  const baseSafe = base && base > 0 ? base : 10;
  // ±1% 随机扰动（可调）
  const factor = 1 + (Math.random() - 0.5) / 50;
  const next = baseSafe * factor;
  return Math.max(0.01, Number(next.toFixed(2)));
}

function driftVolume(base?: number) {
  const b = typeof base === 'number' ? base : 0;
  const delta = Math.floor((Math.random() - 0.5) * 100000);
  return Math.max(0, b + delta);
}

export default async function handler(req: Request): Promise<Response> {
  try {
    if (req.method !== 'POST') {
      return new Response(JSON.stringify({ error: 'Use POST' }), { status: 405 });
    }

    const payload = await req.json().catch(() => ({}));
    const stockCodes: string[] | null = Array.isArray(payload?.stockCodes) ? payload.stockCodes : null;
    const limit: number = typeof payload?.limit === 'number' ? Math.min(Math.max(payload.limit, 1), 500) : 200;

    let query = supabase
      .from('stock_stocks')
      .select('id, stock_code, current_price, volume')
      .limit(limit);

    if (stockCodes && stockCodes.length > 0) {
      query = query.in('stock_code', stockCodes);
    }

    const { data: stocks, error: qErr } = await query;
    if (qErr) throw qErr;

    if (!stocks || stocks.length === 0) {
      return new Response(JSON.stringify({ inserted: 0, message: 'No stocks found' }), { status: 200 });
    }

    const rows = stocks.map((s) => ({
      stock_id: s.id,
      price: driftPrice(Number(s.current_price ?? 10)),
      volume: driftVolume(Number(s.volume ?? 0)),
    }));

    const { error: insErr } = await supabase
      .from('stock_price_ticks')
      .insert(rows);
    if (insErr) throw insErr;

    return new Response(JSON.stringify({ inserted: rows.length }), {
      headers: { 'Content-Type': 'application/json' },
      status: 200,
    });
  } catch (err: any) {
    console.error('realtime-ticks error', err);
    return new Response(JSON.stringify({ error: String(err?.message ?? err) }), { status: 500 });
  }
}