-- Migrate legacy tables (sectors, stocks, ai_analysis, price_history)
-- to prefixed tables (stock_...) with zero-copy rename if possible,
-- otherwise copy data. Safe to run multiple times.

-- 1) Try renaming legacy tables to prefixed ones (zero-copy)
DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='sectors'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='stock_sectors'
  ) THEN
    ALTER TABLE public.sectors RENAME TO stock_sectors;
  END IF;
END $$;

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='stocks'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='stock_stocks'
  ) THEN
    ALTER TABLE public.stocks RENAME TO stock_stocks;
  END IF;
END $$;

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='ai_analysis'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='stock_ai_analysis'
  ) THEN
    ALTER TABLE public.ai_analysis RENAME TO stock_ai_analysis;
  END IF;
END $$;

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='price_history'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='stock_price_history'
  ) THEN
    ALTER TABLE public.price_history RENAME TO stock_price_history;
  END IF;
END $$;

-- 2) If legacy tables still exist, copy their data into prefixed tables
DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='sectors'
  ) THEN
    INSERT INTO stock_sectors (id, name, name_en, description, created_at)
    SELECT id, name, name_en, COALESCE(description, ''), COALESCE(created_at, now())
    FROM sectors
    ON CONFLICT (id) DO NOTHING;
  END IF;
END $$;

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='stocks'
  ) THEN
    INSERT INTO stock_stocks (
      id, stock_code, stock_name, sector_id, market,
      current_price, price_change, price_change_percent,
      volume, market_cap, pe_ratio, updated_at, created_at
    )
    SELECT
      id, stock_code, stock_name, sector_id, market,
      current_price, price_change, price_change_percent,
      volume, market_cap, pe_ratio, updated_at, COALESCE(created_at, now())
    FROM stocks
    ON CONFLICT (id) DO NOTHING;
  END IF;
END $$;

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='ai_analysis'
  ) THEN
    INSERT INTO stock_ai_analysis (
      id, stock_id, analysis_type, content, score, sentiment, key_points, created_at
    )
    SELECT
      id, stock_id, analysis_type, content, score, sentiment, key_points, COALESCE(created_at, now())
    FROM ai_analysis
    ON CONFLICT (id) DO NOTHING;
  END IF;
END $$;

DO $$ BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='price_history'
  ) THEN
    INSERT INTO stock_price_history (
      id, stock_id, date, open_price, close_price, high_price, low_price, volume, created_at
    )
    SELECT
      id, stock_id, date, open_price, close_price, high_price, low_price, volume, COALESCE(created_at, now())
    FROM price_history
    ON CONFLICT (id) DO NOTHING;
  END IF;
END $$;