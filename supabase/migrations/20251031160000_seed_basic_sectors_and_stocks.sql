-- Idempotent seed for core sectors and sample stocks + AI analysis
-- Safe to run multiple times; uses NOT EXISTS / ON CONFLICT guards

-- Ensure core sectors exist
INSERT INTO stock_sectors (name, name_en, description, created_at)
SELECT '电池','Battery','新能源电池及相关产业链企业', now()
WHERE NOT EXISTS (SELECT 1 FROM stock_sectors WHERE name='电池');

INSERT INTO stock_sectors (name, name_en, description, created_at)
SELECT '氢能','Hydrogen Energy','氢能源生产、储存及应用企业', now()
WHERE NOT EXISTS (SELECT 1 FROM stock_sectors WHERE name='氢能');

INSERT INTO stock_sectors (name, name_en, description, created_at)
SELECT '芯片','Chip','集成电路设计与制造企业', now()
WHERE NOT EXISTS (SELECT 1 FROM stock_sectors WHERE name='芯片');

INSERT INTO stock_sectors (name, name_en, description, created_at)
SELECT '半导体','Semiconductor','半导体材料及设备企业', now()
WHERE NOT EXISTS (SELECT 1 FROM stock_sectors WHERE name='半导体');

-- Insert sample stocks for sectors (guarded by stock_code uniqueness)
-- 电池
INSERT INTO stock_stocks (
  id, stock_code, stock_name, sector_id, market,
  current_price, price_change, price_change_percent,
  volume, market_cap, pe_ratio, updated_at, created_at
)
SELECT gen_random_uuid(), '600001', '示例电池A', s.id, '上交所',
  12.34, 0.56, 4.76, 12345678, 1200000000, 15.3, now(), now()
FROM stock_sectors s
WHERE s.name='电池'
  AND NOT EXISTS (SELECT 1 FROM stock_stocks WHERE stock_code='600001');

INSERT INTO stock_stocks (
  id, stock_code, stock_name, sector_id, market,
  current_price, price_change, price_change_percent,
  volume, market_cap, pe_ratio, updated_at, created_at
)
SELECT gen_random_uuid(), '600002', '示例电池B', s.id, '上交所',
  23.45, -0.35, -1.47, 3456789, 800000000, 22.1, now(), now()
FROM stock_sectors s
WHERE s.name='电池'
  AND NOT EXISTS (SELECT 1 FROM stock_stocks WHERE stock_code='600002');

-- 氢能
INSERT INTO stock_stocks (
  id, stock_code, stock_name, sector_id, market,
  current_price, price_change, price_change_percent,
  volume, market_cap, pe_ratio, updated_at, created_at
)
SELECT gen_random_uuid(), '000701', '示例氢能A', s.id, '深交所',
  8.76, 0.12, 1.39, 5678901, 600000000, 18.7, now(), now()
FROM stock_sectors s
WHERE s.name='氢能'
  AND NOT EXISTS (SELECT 1 FROM stock_stocks WHERE stock_code='000701');

-- 芯片
INSERT INTO stock_stocks (
  id, stock_code, stock_name, sector_id, market,
  current_price, price_change, price_change_percent,
  volume, market_cap, pe_ratio, updated_at, created_at
)
SELECT gen_random_uuid(), '688101', '示例芯片A', s.id, '上交所',
  56.78, 1.20, 2.16, 2345678, 3500000000, 38.2, now(), now()
FROM stock_sectors s
WHERE s.name='芯片'
  AND NOT EXISTS (SELECT 1 FROM stock_stocks WHERE stock_code='688101');

-- 半导体
INSERT INTO stock_stocks (
  id, stock_code, stock_name, sector_id, market,
  current_price, price_change, price_change_percent,
  volume, market_cap, pe_ratio, updated_at, created_at
)
SELECT gen_random_uuid(), '603501', '示例半导体A', s.id, '上交所',
  32.10, -0.80, -2.43, 1890000, 1500000000, 28.5, now(), now()
FROM stock_sectors s
WHERE s.name='半导体'
  AND NOT EXISTS (SELECT 1 FROM stock_stocks WHERE stock_code='603501');

-- Optional: add simple AI analysis records for demo
INSERT INTO stock_ai_analysis (
  id, stock_id, analysis_type, content, score, sentiment, key_points, created_at
)
SELECT gen_random_uuid(), st.id, 'summary', '示例分析：基本面稳健，短期波动可控。', 75, 'neutral', '[]'::jsonb, now()
FROM stock_stocks st
WHERE st.stock_code IN ('600001','600002','000701','688101','603501')
  AND NOT EXISTS (
    SELECT 1 FROM stock_ai_analysis a WHERE a.stock_id = st.id
  );