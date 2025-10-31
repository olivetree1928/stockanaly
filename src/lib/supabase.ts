import { createClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

export const supabase = createClient(supabaseUrl, supabaseAnonKey);

export type Sector = {
  id: string;
  name: string;
  name_en: string;
  description: string;
  created_at: string;
};

export type Stock = {
  id: string;
  stock_code: string;
  stock_name: string;
  sector_id: string;
  market: string;
  current_price: number;
  price_change: number;
  price_change_percent: number;
  volume: number;
  market_cap: number;
  pe_ratio: number;
  updated_at: string;
  created_at: string;
};

export type AIAnalysis = {
  id: string;
  stock_id: string;
  analysis_type: string;
  content: string;
  score: number;
  sentiment: string;
  key_points: Array<{ title: string; content: string }>;
  created_at: string;
};

export type PriceHistory = {
  id: string;
  stock_id: string;
  date: string;
  open_price: number;
  close_price: number;
  high_price: number;
  low_price: number;
  volume: number;
  created_at: string;
};

export type Fundamentals = {
  id: string;
  stock_id: string;
  pe_ratio: number | null;
  pb_ratio: number | null;
  market_cap: number | null;
  eps: number | null;
  updated_at: string;
  created_at: string;
};

export type NewsArticle = {
  id: string;
  stock_id: string | null;
  source: string | null;
  headline: string;
  content: string | null;
  url: string | null;
  published_at: string;
  sentiment: string | null;
  sentiment_score: number | null;
  created_at: string;
};

export type Score = {
  id: string;
  stock_id: string;
  score_type: 'technical' | 'valuation' | 'news_sentiment';
  score: number;
  detail: any;
  created_at: string;
};

export type Signal = {
  id: string;
  stock_id: string;
  timeframe: 'long' | 'swing' | 'short';
  recommendation: string;
  stop_loss: number | null;
  take_profit: number | null;
  position_pct: number | null;
  rationale: string | null;
  created_at: string;
};

export type Candle = {
  id: string;
  stock_id: string;
  interval: '1m' | '5m' | '15m' | '1h' | '1d';
  ts: string;
  open: number;
  high: number;
  low: number;
  close: number;
  volume: number;
  created_at: string;
};
