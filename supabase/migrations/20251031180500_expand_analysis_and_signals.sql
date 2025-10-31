-- Expand analysis pipeline: candles, fundamentals, news, scores, signals
-- Requires: pgcrypto (for gen_random_uuid), pg_cron (optional), existing tables stock_stocks, stock_price_history

BEGIN;

-- 1) Candles (OHLCV)
CREATE TABLE IF NOT EXISTS public.stock_candles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid NOT NULL REFERENCES public.stock_stocks(id) ON DELETE CASCADE,
  interval text NOT NULL CHECK (interval IN ('1m','5m','15m','1h','1d')),
  ts timestamptz NOT NULL,
  open numeric NOT NULL,
  high numeric NOT NULL,
  low numeric NOT NULL,
  close numeric NOT NULL,
  volume bigint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (stock_id, interval, ts)
);

-- 2) Fundamentals (PE/PB/MarketCap)
CREATE TABLE IF NOT EXISTS public.stock_fundamentals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid NOT NULL UNIQUE REFERENCES public.stock_stocks(id) ON DELETE CASCADE,
  pe_ratio numeric,
  pb_ratio numeric,
  market_cap numeric,
  eps numeric,
  updated_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 3) News
CREATE TABLE IF NOT EXISTS public.news_articles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid REFERENCES public.stock_stocks(id) ON DELETE SET NULL,
  source text,
  headline text NOT NULL,
  content text,
  url text,
  published_at timestamptz NOT NULL,
  sentiment text,
  sentiment_score numeric,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_news_articles_stock_published ON public.news_articles(stock_id, published_at DESC);

-- 4) Scores (technical / valuation / news_sentiment)
CREATE TABLE IF NOT EXISTS public.stock_scores (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid NOT NULL REFERENCES public.stock_stocks(id) ON DELETE CASCADE,
  score_type text NOT NULL CHECK (score_type IN ('technical','valuation','news_sentiment')),
  score numeric NOT NULL,
  detail jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (stock_id, score_type)
);

-- 5) Signals (long / swing / short)
CREATE TABLE IF NOT EXISTS public.stock_signals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid NOT NULL REFERENCES public.stock_stocks(id) ON DELETE CASCADE,
  timeframe text NOT NULL CHECK (timeframe IN ('long','swing','short')),
  recommendation text NOT NULL,
  stop_loss numeric,
  take_profit numeric,
  position_pct numeric,
  rationale text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (stock_id, timeframe)
);

-- RLS Policies: allow anon SELECT only
ALTER TABLE public.stock_candles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_fundamentals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.news_articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_scores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_signals ENABLE ROW LEVEL SECURITY;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_roles WHERE rolname = 'anon'
  ) THEN
    -- Skip if role isn't present (e.g., non-Supabase env)
    RAISE NOTICE 'Role anon not found, skipping RLS policies';
  ELSE
    CREATE POLICY IF NOT EXISTS select_candles_for_all ON public.stock_candles FOR SELECT TO anon USING (true);
    CREATE POLICY IF NOT EXISTS select_fundamentals_for_all ON public.stock_fundamentals FOR SELECT TO anon USING (true);
    CREATE POLICY IF NOT EXISTS select_news_for_all ON public.news_articles FOR SELECT TO anon USING (true);
    CREATE POLICY IF NOT EXISTS select_scores_for_all ON public.stock_scores FOR SELECT TO anon USING (true);
    CREATE POLICY IF NOT EXISTS select_signals_for_all ON public.stock_signals FOR SELECT TO anon USING (true);
  END IF;
END $$;

-- Add to Realtime publication
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.stock_scores;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.stock_signals;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.news_articles;
  END IF;
END $$;

-- Helper: clamp function
CREATE OR REPLACE FUNCTION public.fn_clamp(val numeric, lo numeric, hi numeric)
RETURNS numeric LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN val < lo THEN lo WHEN val > hi THEN hi ELSE val END;
$$;

-- Compute technical score using daily price history (MA trend + momentum)
CREATE OR REPLACE FUNCTION public.fn_compute_technical_score(p_stock_id uuid)
RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE
  ma5 numeric;
  ma20 numeric;
  last_close numeric;
  momentum numeric;
  score numeric := 50;
BEGIN
  -- moving averages from price history
  SELECT avg(close_price)::numeric INTO ma5
    FROM public.stock_price_history
    WHERE stock_id = p_stock_id
    ORDER BY date DESC
    LIMIT 5;
  SELECT avg(close_price)::numeric INTO ma20
    FROM public.stock_price_history
    WHERE stock_id = p_stock_id
    ORDER BY date DESC
    LIMIT 20;
  SELECT close_price::numeric INTO last_close
    FROM public.stock_price_history
    WHERE stock_id = p_stock_id
    ORDER BY date DESC
    LIMIT 1;

  -- simple momentum: sum of last 5 daily returns
  SELECT coalesce(sum((close_price - lag(close_price) OVER (ORDER BY date)) / nullif(lag(close_price) OVER (ORDER BY date),0)),0)::numeric
    INTO momentum
    FROM (
      SELECT close_price, date
      FROM public.stock_price_history
      WHERE stock_id = p_stock_id
      ORDER BY date DESC
      LIMIT 6
    ) s
    ORDER BY s.date;

  IF ma5 IS NULL OR ma20 IS NULL OR last_close IS NULL THEN
    RETURN 50; -- neutral if insufficient data
  END IF;

  -- trend component
  score := 50 + CASE WHEN ma5 > ma20 THEN 20 ELSE -20 END;
  -- distance from MA20 (scaled)
  score := score + fn_clamp(((last_close - ma20)/NULLIF(ma20,0))*100, -15, 15);
  -- momentum scaled
  score := score + fn_clamp(momentum*100, -15, 15);
  RETURN fn_clamp(score, 0, 100);
END $$;

-- Compute valuation score from fundamentals (lower PE/PB better)
CREATE OR REPLACE FUNCTION public.fn_compute_valuation_score(p_stock_id uuid)
RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE
  pe numeric;
  pb numeric;
  score numeric := 50;
  pe_thr numeric := 20; -- heuristic thresholds
  pb_thr numeric := 2.5;
BEGIN
  SELECT pe_ratio, pb_ratio INTO pe, pb
    FROM public.stock_fundamentals
    WHERE stock_id = p_stock_id;

  IF pe IS NULL AND pb IS NULL THEN
    RETURN 50; -- neutral
  END IF;

  IF pe IS NOT NULL THEN
    score := score + fn_clamp((pe_thr - pe) / NULLIF(pe_thr,0) * 50, -40, 40);
  END IF;
  IF pb IS NOT NULL THEN
    score := score + fn_clamp((pb_thr - pb) / NULLIF(pb_thr,0) * 30, -30, 30);
  END IF;

  RETURN fn_clamp(score, 0, 100);
END $$;

-- Compute news sentiment score: average last 7 days sentiment_score
CREATE OR REPLACE FUNCTION public.fn_compute_news_sentiment_score(p_stock_id uuid)
RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE
  avg_sent numeric;
BEGIN
  SELECT avg(sentiment_score)::numeric INTO avg_sent
    FROM public.news_articles
    WHERE stock_id = p_stock_id
      AND published_at >= now() - interval '7 days';
  IF avg_sent IS NULL THEN
    RETURN 50; -- neutral
  END IF;
  RETURN fn_clamp(avg_sent * 100, 0, 100); -- assume sentiment_score in [0,1]
END $$;

-- Upsert scores and derive signals
CREATE OR REPLACE FUNCTION public.fn_update_scores_and_signals(p_stock_id uuid)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  tech numeric := 50;
  val numeric := 50;
  news numeric := 50;
  last_close numeric;
  low20 numeric;
  rec_long text;
  rec_swing text;
  rec_short text;
  pos_long numeric := 20;
  pos_swing numeric := 20;
  pos_short numeric := 10;
  sl_long numeric;
  tp_long numeric;
  sl_swing numeric;
  tp_swing numeric;
  sl_short numeric;
  tp_short numeric;
BEGIN
  tech := fn_compute_technical_score(p_stock_id);
  val := fn_compute_valuation_score(p_stock_id);
  news := fn_compute_news_sentiment_score(p_stock_id);

  -- Upsert scores
  INSERT INTO public.stock_scores(stock_id, score_type, score, detail)
    VALUES (p_stock_id, 'technical', tech, jsonb_build_object('ma', 'trend+momentum'))
  ON CONFLICT (stock_id, score_type) DO UPDATE
    SET score = EXCLUDED.score, detail = EXCLUDED.detail, created_at = now();

  INSERT INTO public.stock_scores(stock_id, score_type, score, detail)
    VALUES (p_stock_id, 'valuation', val, jsonb_build_object('pe_pb', 'margin_of_safety'))
  ON CONFLICT (stock_id, score_type) DO UPDATE
    SET score = EXCLUDED.score, detail = EXCLUDED.detail, created_at = now();

  INSERT INTO public.stock_scores(stock_id, score_type, score, detail)
    VALUES (p_stock_id, 'news_sentiment', news, jsonb_build_object('window_days', 7))
  ON CONFLICT (stock_id, score_type) DO UPDATE
    SET score = EXCLUDED.score, detail = EXCLUDED.detail, created_at = now();

  -- Reference prices
  SELECT close_price::numeric INTO last_close
    FROM public.stock_price_history
    WHERE stock_id = p_stock_id
    ORDER BY date DESC
    LIMIT 1;
  SELECT min(low_price)::numeric INTO low20
    FROM (
      SELECT low_price
      FROM public.stock_price_history
      WHERE stock_id = p_stock_id
      ORDER BY date DESC
      LIMIT 20
    ) s;

  -- Long-term signal
  rec_long := CASE WHEN tech > 60 AND val > 60 AND news >= 50 THEN '加仓' ELSE '观望' END;
  pos_long := CASE WHEN rec_long = '加仓' THEN 50 ELSE 20 END;
  sl_long := COALESCE(low20, last_close * 0.92);
  tp_long := COALESCE(last_close * 1.20, NULL);
  INSERT INTO public.stock_signals(stock_id, timeframe, recommendation, stop_loss, take_profit, position_pct, rationale)
    VALUES (p_stock_id, 'long', rec_long, sl_long, tp_long, pos_long, '基于技术/估值/新闻综合评分')
  ON CONFLICT (stock_id, timeframe) DO UPDATE
    SET recommendation = EXCLUDED.recommendation,
        stop_loss = EXCLUDED.stop_loss,
        take_profit = EXCLUDED.take_profit,
        position_pct = EXCLUDED.position_pct,
        rationale = EXCLUDED.rationale,
        created_at = now();

  -- Swing signal (5-15日)
  rec_swing := CASE WHEN tech >= 70 THEN '买入' WHEN tech >= 55 THEN '轻仓' ELSE '观望' END;
  pos_swing := CASE WHEN tech >= 70 THEN 40 WHEN tech >= 55 THEN 20 ELSE 0 END;
  sl_swing := COALESCE(last_close * 0.95, NULL);
  tp_swing := COALESCE(last_close * 1.12, NULL);
  INSERT INTO public.stock_signals(stock_id, timeframe, recommendation, stop_loss, take_profit, position_pct, rationale)
    VALUES (p_stock_id, 'swing', rec_swing, sl_swing, tp_swing, pos_swing, '趋势+动能为主')
  ON CONFLICT (stock_id, timeframe) DO UPDATE
    SET recommendation = EXCLUDED.recommendation,
        stop_loss = EXCLUDED.stop_loss,
        take_profit = EXCLUDED.take_profit,
        position_pct = EXCLUDED.position_pct,
        rationale = EXCLUDED.rationale,
        created_at = now();

  -- Short-term signal (1-3日)
  rec_short := CASE WHEN tech >= 75 THEN '快进快出' WHEN tech >= 60 THEN '尝试' ELSE '观望' END;
  pos_short := CASE WHEN tech >= 75 THEN 30 WHEN tech >= 60 THEN 15 ELSE 0 END;
  sl_short := COALESCE(last_close * 0.98, NULL);
  tp_short := COALESCE(last_close * 1.05, NULL);
  INSERT INTO public.stock_signals(stock_id, timeframe, recommendation, stop_loss, take_profit, position_pct, rationale)
    VALUES (p_stock_id, 'short', rec_short, sl_short, tp_short, pos_short, '动能与风险控制')
  ON CONFLICT (stock_id, timeframe) DO UPDATE
    SET recommendation = EXCLUDED.recommendation,
        stop_loss = EXCLUDED.stop_loss,
        take_profit = EXCLUDED.take_profit,
        position_pct = EXCLUDED.position_pct,
        rationale = EXCLUDED.rationale,
        created_at = now();
END $$;

-- Triggers: fundamentals/news/price updates should refresh scores/signals
CREATE OR REPLACE FUNCTION public.tr_on_fundamentals_refresh()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM public.fn_update_scores_and_signals(NEW.stock_id);
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.tr_on_news_refresh()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.stock_id IS NOT NULL THEN
    PERFORM public.fn_update_scores_and_signals(NEW.stock_id);
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.tr_on_price_history_refresh()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM public.fn_update_scores_and_signals(NEW.stock_id);
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trig_fundamentals_refresh ON public.stock_fundamentals;
CREATE TRIGGER trig_fundamentals_refresh
AFTER INSERT OR UPDATE ON public.stock_fundamentals
FOR EACH ROW EXECUTE FUNCTION public.tr_on_fundamentals_refresh();

DROP TRIGGER IF EXISTS trig_news_refresh ON public.news_articles;
CREATE TRIGGER trig_news_refresh
AFTER INSERT OR UPDATE ON public.news_articles
FOR EACH ROW EXECUTE FUNCTION public.tr_on_news_refresh();

DROP TRIGGER IF EXISTS trig_price_history_refresh ON public.stock_price_history;
CREATE TRIGGER trig_price_history_refresh
AFTER INSERT OR UPDATE ON public.stock_price_history
FOR EACH ROW EXECUTE FUNCTION public.tr_on_price_history_refresh();

-- Optional: daily recompute at 08:00 for all stocks
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'cron') THEN
    PERFORM cron.schedule('daily_recompute_scores_signals', '0 8 * * *', $$
      DO $$
      DECLARE r record;
      BEGIN
        FOR r IN SELECT id FROM public.stock_stocks LOOP
          PERFORM public.fn_update_scores_and_signals(r.id);
        END LOOP;
      END $$;
      $$);
  END IF;
END $$;

COMMIT;