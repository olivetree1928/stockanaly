/*
  # Chinese Stock Analysis System Schema

  ## Overview
  Creates comprehensive database structure for A-share stock analysis system with AI capabilities

  ## New Tables
  
  ### 1. `sectors`
  Stores industry sector information for categorization
  - `id` (uuid, primary key) - Unique sector identifier
  - `name` (text) - Sector name in Chinese (电池, 氢能, 芯片, 半导体, 医疗)
  - `name_en` (text) - English name for reference
  - `description` (text) - Sector description
  - `created_at` (timestamptz) - Record creation time

  ### 2. `stocks`
  Main stock information table for A-share markets
  - `id` (uuid, primary key) - Unique stock identifier
  - `stock_code` (text, unique) - Stock code (e.g., 600000, 000001)
  - `stock_name` (text) - Company name in Chinese
  - `sector_id` (uuid, foreign key) - Reference to sectors table
  - `market` (text) - Market type (上交所, 深交所)
  - `current_price` (numeric) - Current trading price
  - `price_change` (numeric) - Price change amount
  - `price_change_percent` (numeric) - Price change percentage
  - `volume` (bigint) - Trading volume
  - `market_cap` (numeric) - Market capitalization
  - `pe_ratio` (numeric) - Price-to-earnings ratio
  - `updated_at` (timestamptz) - Last price update time
  - `created_at` (timestamptz) - Record creation time

  ### 3. `ai_analysis`
  Stores AI-generated analysis reports for stocks
  - `id` (uuid, primary key) - Unique analysis identifier
  - `analysis_type` (text) - Type of analysis (technical, fundamental, sentiment)
  - `content` (text) - AI-generated analysis content
  - `score` (integer) - Analysis score (0-100)
  - `sentiment` (text) - Overall sentiment (positive, neutral, negative)
  - `key_points` (jsonb) - Key analysis points in structured format
  - `created_at` (timestamptz) - Analysis generation time

  ### 4. `price_history`
  Historical price data for charting and trend analysis
  - `id` (uuid, primary key) - Unique record identifier
  - `stock_id` (uuid, foreign key) - Reference to stocks table
  - `date` (date) - Trading date
  - `open_price` (numeric) - Opening price
  - `close_price` (numeric) - Closing price
  - `high_price` (numeric) - Highest price
  - `low_price` (numeric) - Lowest price
  - `volume` (bigint) - Trading volume
  - `created_at` (timestamptz) - Record creation time

  ## Security
  - Enable RLS on all tables
  - Allow public read access for stock data (read-only system)
  - Restrict write operations to authenticated service users only

  ## Indexes
  - Create indexes on frequently queried columns for performance
  - sector_id, stock_code, market for fast lookups
  - date for historical data queries
*/

-- Create sectors table (prefixed)
CREATE TABLE IF NOT EXISTS stock_sectors (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  name_en text NOT NULL,
  description text DEFAULT '',
  created_at timestamptz DEFAULT now()
);

-- Create stocks table (prefixed)
CREATE TABLE IF NOT EXISTS stock_stocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_code text UNIQUE NOT NULL,
  stock_name text NOT NULL,
  sector_id uuid REFERENCES stock_sectors(id),
  market text NOT NULL,
  current_price numeric(10,2) DEFAULT 0,
  price_change numeric(10,2) DEFAULT 0,
  price_change_percent numeric(5,2) DEFAULT 0,
  volume bigint DEFAULT 0,
  market_cap numeric(20,2) DEFAULT 0,
  pe_ratio numeric(10,2) DEFAULT 0,
  updated_at timestamptz DEFAULT now(),
  created_at timestamptz DEFAULT now()
);

-- Create ai_analysis table (prefixed)
CREATE TABLE IF NOT EXISTS stock_ai_analysis (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid REFERENCES stock_stocks(id) ON DELETE CASCADE,
  analysis_type text NOT NULL,
  content text NOT NULL,
  score integer DEFAULT 0,
  sentiment text DEFAULT 'neutral',
  key_points jsonb DEFAULT '[]'::jsonb,
  created_at timestamptz DEFAULT now()
);

-- Create price_history table (prefixed)
CREATE TABLE IF NOT EXISTS stock_price_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stock_id uuid REFERENCES stock_stocks(id) ON DELETE CASCADE,
  date date NOT NULL,
  open_price numeric(10,2) NOT NULL,
  close_price numeric(10,2) NOT NULL,
  high_price numeric(10,2) NOT NULL,
  low_price numeric(10,2) NOT NULL,
  volume bigint DEFAULT 0,
  created_at timestamptz DEFAULT now(),
  UNIQUE(stock_id, date)
);

-- Create indexes for performance (updated table names)
CREATE INDEX IF NOT EXISTS idx_stocks_code ON stock_stocks(stock_code);
CREATE INDEX IF NOT EXISTS idx_stocks_market ON stock_stocks(market);
CREATE INDEX IF NOT EXISTS idx_ai_analysis_stock_id ON stock_ai_analysis(stock_id);
CREATE INDEX IF NOT EXISTS idx_price_history_stock_id ON stock_price_history(stock_id);
CREATE INDEX IF NOT EXISTS idx_price_history_date ON stock_price_history(date);

-- Enable Row Level Security (updated table names)
ALTER TABLE stock_sectors ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_stocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_ai_analysis ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_price_history ENABLE ROW LEVEL SECURITY;

-- RLS Policies for public read access (updated table names)
CREATE POLICY "Public users can view sectors"
  ON stock_sectors FOR SELECT
  TO anon
  USING (true);

CREATE POLICY "Public users can view stocks"
  ON stock_stocks FOR SELECT
  TO anon
  USING (true);

CREATE POLICY "Public users can view ai analysis"
  ON stock_ai_analysis FOR SELECT
  TO anon
  USING (true);

CREATE POLICY "Public users can view price history"
  ON stock_price_history FOR SELECT
  TO anon
  USING (true);

-- Insert initial sector data (updated table name)
INSERT INTO stock_sectors (name, name_en, description) VALUES
  ('电池', 'Battery', '新能源电池及相关产业链企业'),
  ('氢能', 'Hydrogen Energy', '氢能源生产、储存及应用企业'),
  ('芯片', 'Chip', '集成电路设计与制造企业'),
  ('半导体', 'Semiconductor', '半导体材料及设备企业')
ON CONFLICT DO NOTHING;