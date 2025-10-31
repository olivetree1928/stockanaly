-- Seed 5+ real A-share stocks per sector (idempotent)
-- Ensures sectors exist, then upserts stocks by stock_code

-- 1) Ensure sectors exist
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

INSERT INTO stock_sectors (name, name_en, description, created_at)
SELECT 'AI','AI','人工智能相关企业', now()
WHERE NOT EXISTS (SELECT 1 FROM stock_sectors WHERE name='AI');

INSERT INTO stock_sectors (name, name_en, description, created_at)
SELECT '汽车','Automotive','汽车与智能汽车产业链', now()
WHERE NOT EXISTS (SELECT 1 FROM stock_sectors WHERE name='汽车');

-- Helper: upsert function pattern via ON CONFLICT(stock_code)
-- We provide market based on code prefix: 6xxxx = 上交所, 0/2/3xxxx = 深交所

-- 2) 电池 (>=6 stocks)
INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '300750','宁德时代', id, '深交所' FROM stock_sectors WHERE name='电池'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002594','比亚迪', id, '深交所' FROM stock_sectors WHERE name='电池'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '300014','亿纬锂能', id, '深交所' FROM stock_sectors WHERE name='电池'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002466','天齐锂业', id, '深交所' FROM stock_sectors WHERE name='电池'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002460','赣锋锂业', id, '深交所' FROM stock_sectors WHERE name='电池'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002074','国轩高科', id, '深交所' FROM stock_sectors WHERE name='电池'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

-- 3) 氢能 (>=6 stocks)
INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '000723','美锦能源', id, '深交所' FROM stock_sectors WHERE name='氢能'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '000338','潍柴动力', id, '深交所' FROM stock_sectors WHERE name='氢能'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002639','雪人股份', id, '深交所' FROM stock_sectors WHERE name='氢能'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '300435','中泰股份', id, '深交所' FROM stock_sectors WHERE name='氢能'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '300471','厚普股份', id, '深交所' FROM stock_sectors WHERE name='氢能'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002274','华昌化工', id, '深交所' FROM stock_sectors WHERE name='氢能'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

-- 4) 芯片 (>=6 stocks)
INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '603986','兆易创新', id, '上交所' FROM stock_sectors WHERE name='芯片'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '300782','卓胜微', id, '深交所' FROM stock_sectors WHERE name='芯片'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '603501','韦尔股份', id, '上交所' FROM stock_sectors WHERE name='芯片'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '688012','中微公司', id, '上交所' FROM stock_sectors WHERE name='芯片'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '688008','澜起科技', id, '上交所' FROM stock_sectors WHERE name='芯片'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '600745','闻泰科技', id, '上交所' FROM stock_sectors WHERE name='芯片'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

-- 5) 半导体 (>=6 stocks)
INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '688981','中芯国际', id, '上交所' FROM stock_sectors WHERE name='半导体'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '688396','华润微', id, '上交所' FROM stock_sectors WHERE name='半导体'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '600703','三安光电', id, '上交所' FROM stock_sectors WHERE name='半导体'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '600460','士兰微', id, '上交所' FROM stock_sectors WHERE name='半导体'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '688126','上海硅产业', id, '上交所' FROM stock_sectors WHERE name='半导体'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '300604','长川科技', id, '深交所' FROM stock_sectors WHERE name='半导体'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

-- 6) AI (>=6 stocks)
INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002230','科大讯飞', id, '深交所' FROM stock_sectors WHERE name='AI'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '603019','中科曙光', id, '上交所' FROM stock_sectors WHERE name='AI'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '600588','用友网络', id, '上交所' FROM stock_sectors WHERE name='AI'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002415','海康威视', id, '深交所' FROM stock_sectors WHERE name='AI'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '002236','大华股份', id, '深交所' FROM stock_sectors WHERE name='AI'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '601360','三六零', id, '上交所' FROM stock_sectors WHERE name='AI'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

-- 7) 汽车 (>=6 stocks)
INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '600104','上汽集团', id, '上交所' FROM stock_sectors WHERE name='汽车'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '601633','长城汽车', id, '上交所' FROM stock_sectors WHERE name='汽车'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '000625','长安汽车', id, '深交所' FROM stock_sectors WHERE name='汽车'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '601238','广汽集团', id, '上交所' FROM stock_sectors WHERE name='汽车'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '600418','江淮汽车', id, '上交所' FROM stock_sectors WHERE name='汽车'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();

INSERT INTO stock_stocks (stock_code, stock_name, sector_id, market)
SELECT '601777','力帆科技', id, '上交所' FROM stock_sectors WHERE name='汽车'
ON CONFLICT (stock_code) DO UPDATE SET stock_name=EXCLUDED.stock_name, sector_id=EXCLUDED.sector_id, market=EXCLUDED.market, updated_at=now();