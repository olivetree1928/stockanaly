-- Realtime price ticks and AI analysis pipeline

-- 1) Create realtime tick table
CREATE TABLE IF NOT EXISTS public.stock_price_ticks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid NOT NULL REFERENCES public.stock_stocks(id) ON DELETE CASCADE,
  ts timestamptz NOT NULL DEFAULT now(),
  price numeric(10,2) NOT NULL,
  volume bigint DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_price_ticks_stock_ts ON public.stock_price_ticks(stock_id, ts);

-- Enable RLS and public read policy
ALTER TABLE public.stock_price_ticks ENABLE ROW LEVEL SECURITY;
CREATE POLICY IF NOT EXISTS "Public users can view price ticks"
  ON public.stock_price_ticks FOR SELECT
  TO anon
  USING (true);

-- 2) Ensure unique key for upserting analysis per stock/type
CREATE UNIQUE INDEX IF NOT EXISTS uniq_ai_analysis_stock_type
  ON public.stock_ai_analysis(stock_id, analysis_type);

-- 3) Function: on new tick, update stock snapshot and compute analysis
CREATE OR REPLACE FUNCTION public.fn_on_new_tick_update_stock_and_analysis()
RETURNS trigger AS $$
DECLARE
  prev_price numeric(10,2);
  change numeric(10,2);
  change_pct numeric(5,2);
  ma5 numeric(10,4);
  ma20 numeric(10,4);
  sentiment text;
  score integer;
  content text;
BEGIN
  -- Read previous snapshot price
  SELECT current_price INTO prev_price FROM public.stock_stocks WHERE id = NEW.stock_id;
  IF prev_price IS NULL THEN
    prev_price := NEW.price; -- first tick fallback
  END IF;

  change := NEW.price - prev_price;
  IF NEW.price = 0 THEN
    change_pct := 0;
  ELSE
    change_pct := (change / NULLIF(prev_price, 0)) * 100;
  END IF;

  -- Update stock snapshot
  UPDATE public.stock_stocks
  SET current_price = NEW.price,
      price_change = change,
      price_change_percent = COALESCE(change_pct, 0),
      volume = GREATEST(0, COALESCE(volume,0) + NEW.volume),
      updated_at = NOW()
  WHERE id = NEW.stock_id;

  -- Compute moving averages from last ticks
  SELECT AVG(price) FROM (
    SELECT price FROM public.stock_price_ticks WHERE stock_id = NEW.stock_id ORDER BY ts DESC LIMIT 5
  ) t INTO ma5;

  SELECT AVG(price) FROM (
    SELECT price FROM public.stock_price_ticks WHERE stock_id = NEW.stock_id ORDER BY ts DESC LIMIT 20
  ) t2 INTO ma20;

  IF ma5 IS NULL THEN ma5 := NEW.price; END IF;
  IF ma20 IS NULL THEN ma20 := ma5; END IF;

  -- Simple sentiment and score heuristic
  IF ma5 > ma20 THEN
    sentiment := 'positive';
    score := LEAST(100, GREATEST(60, 70 + ROUND((ma5 - ma20) / NULLIF(ma20,0) * 100)::int));
  ELSIF ma5 < ma20 THEN
    sentiment := 'negative';
    score := LEAST(100, GREATEST(40, 50 - ROUND((ma20 - ma5) / NULLIF(ma20,0) * 100)::int));
  ELSE
    sentiment := 'neutral';
    score := 55;
  END IF;

  content := format('实时分析：MA5=%.3f, MA20=%.3f，趋势：%s。价格变动：%.2f%%。', ma5, ma20, sentiment, COALESCE(change_pct,0));

  -- Upsert analysis (type = realtime)
  INSERT INTO public.stock_ai_analysis (stock_id, analysis_type, content, score, sentiment, key_points, created_at)
  VALUES (NEW.stock_id, 'realtime', content, score, sentiment, jsonb_build_array(
    jsonb_build_object('ma5', ma5),
    jsonb_build_object('ma20', ma20),
    jsonb_build_object('change_pct', COALESCE(change_pct,0))
  ), NOW())
  ON CONFLICT (stock_id, analysis_type)
  DO UPDATE SET
    content = EXCLUDED.content,
    score = EXCLUDED.score,
    sentiment = EXCLUDED.sentiment,
    key_points = EXCLUDED.key_points,
    created_at = NOW();

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 4) Trigger on insert into price ticks
DROP TRIGGER IF EXISTS trg_on_new_tick_update ON public.stock_price_ticks;
CREATE TRIGGER trg_on_new_tick_update
AFTER INSERT ON public.stock_price_ticks
FOR EACH ROW
EXECUTE FUNCTION public.fn_on_new_tick_update_stock_and_analysis();

-- 5) Add tables to Realtime publication
DO $$
BEGIN
  BEGIN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.stock_price_ticks';
  EXCEPTION WHEN others THEN NULL; END;
  BEGIN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.stock_ai_analysis';
  EXCEPTION WHEN others THEN NULL; END;
END$$;

-- 6) Demo pg_cron job: insert ticks every 1 minute (safe if already exists)
CREATE EXTENSION IF NOT EXISTS pg_cron;
DO $$
DECLARE existing_job_id integer;
BEGIN
  SELECT jobid INTO existing_job_id FROM cron.job WHERE jobname = 'demo_insert_price_ticks';
  IF existing_job_id IS NULL THEN
    PERFORM cron.schedule(
      'demo_insert_price_ticks',
      '*/1 * * * *',
      $$
      INSERT INTO public.stock_price_ticks (stock_id, price, volume)
      SELECT id,
             GREATEST(0.01, current_price * (1 + (random() - 0.5) / 50.0)),
             GREATEST(0, COALESCE(volume,0) + ((random() - 0.5) * 100000)::bigint)
      FROM public.stock_stocks;
      $$
    );
  END IF;
END$$;