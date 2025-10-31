-- Enable Supabase Realtime for our tables and schedule a demo price updater

-- 1) Ensure our tables are included in the realtime publication
-- Calling ADD TABLE repeatedly is harmless if already added
DO $$
BEGIN
  BEGIN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE stock_sectors';
  EXCEPTION WHEN others THEN
    -- ignore if already added
    NULL;
  END;

  BEGIN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE stock_stocks';
  EXCEPTION WHEN others THEN
    -- ignore if already added
    NULL;
  END;
END$$;

-- 2) Enable pg_cron and schedule a lightweight demo job to mutate prices, so you
--    can immediately observe Realtime updates in the UI. Adjust or remove in production.
CREATE EXTENSION IF NOT EXISTS pg_cron;

-- Create job only if it does not exist
DO $$
DECLARE
  existing_job_id integer;
BEGIN
  SELECT jobid INTO existing_job_id FROM cron.job WHERE jobname = 'demo_update_stock_prices';
  IF existing_job_id IS NULL THEN
    PERFORM cron.schedule(
      'demo_update_stock_prices',
      '*/1 * * * *', -- every 1 minute
      $$
      UPDATE public.stock_stocks
      SET 
        current_price = GREATEST(0.01, current_price * (1 + (random() - 0.5) / 50.0)),
        price_change = current_price - COALESCE(NULLIF(current_price, 0), current_price),
        price_change_percent = CASE WHEN current_price = 0 THEN 0 ELSE (price_change / current_price) * 100 END,
        updated_at = NOW()
      WHERE current_price IS NOT NULL;
      $$
    );
  END IF;
END$$;

-- Note: In production, replace the demo cron with a job that ingests
-- real market data via Edge Functions or external ETL, writing into stock_stocks
-- and (optionally) a separate price events/history table.