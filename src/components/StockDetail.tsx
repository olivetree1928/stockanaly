import { X, TrendingUp, TrendingDown, BarChart3, Brain } from 'lucide-react';
import React from 'react';
import type { Stock, AIAnalysis, Score, Signal, NewsArticle } from '../lib/supabase';

interface StockDetailProps {
  stock: Stock;
  analysis: AIAnalysis | null;
  scores: Score[];
  signals: Signal[];
  news: NewsArticle[];
  onClose: () => void;
  onLoadMoreNews?: () => void;
}

export const StockDetail: React.FC<StockDetailProps> = ({ stock, analysis, scores, signals, news, onClose, onLoadMoreNews }) => {
  const technical = scores.find(s => s.score_type === 'technical');
  const valuation = scores.find(s => s.score_type === 'valuation');
  const sentiment = scores.find(s => s.score_type === 'news_sentiment');

  const longSig = signals.find(s => s.timeframe === 'long');
  const swingSig = signals.find(s => s.timeframe === 'swing');
  const shortSig = signals.find(s => s.timeframe === 'short');

  const fmtPct = (v?: number) => (v != null ? `${Math.round(v)}%` : '-');

  return (
    <div className="fixed inset-0 bg-black/30 flex items-end sm:items-center justify-center z-50">
      <div className="bg-white w-full sm:w-[900px] max-h-[90vh] rounded-t-2xl sm:rounded-2xl shadow-xl overflow-y-auto">
        <div className="flex items-center justify-between p-4 border-b">
          <div>
            <h3 className="text-xl font-semibold text-gray-900">{stock.stock_name}（{stock.stock_code}）</h3>
            <p className="text-sm text-gray-600">{stock.market} · 市值 {Math.round(stock.market_cap / 1e8)} 亿</p>
          </div>
          <button onClick={onClose} className="px-3 py-1.5 rounded-lg bg-gray-100 hover:bg-gray-200 text-gray-800">关闭</button>
        </div>

        <div className="p-4 space-y-6">
          {/* AI 智能分析 */}
          <section>
            <h4 className="text-lg font-semibold text-gray-900 mb-3">AI 智能分析</h4>
            {analysis ? (
              <div className="space-y-4">
                <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                  <div className="p-4 rounded-lg bg-blue-50">
                    <p className="text-sm text-gray-700 mb-1">趋势解读</p>
                    <p className="text-gray-900 font-medium">{analysis.trend_summary ?? '—'}</p>
                  </div>
                  <div className="p-4 rounded-lg bg-indigo-50">
                    <p className="text-sm text-gray-700 mb-1">动能解读</p>
                    <p className="text-gray-900 font-medium">{analysis.momentum_summary ?? '—'}</p>
                  </div>
                  <div className="p-4 rounded-lg bg-purple-50">
                    <p className="text-sm text-gray-700 mb-1">风险提示</p>
                    <p className="text-gray-900 font-medium">{analysis.risk_summary ?? '—'}</p>
                  </div>
                </div>
                <div className="p-4 rounded-lg border">
                  <div className="flex items-center gap-3 text-sm text-gray-600">
                    <span>综合评分：<span className="font-semibold text-gray-900">{analysis.score ?? '—'}</span></span>
                    <span>情绪：<span className="px-2 py-0.5 rounded bg-gray-100 text-gray-800 text-xs">{analysis.sentiment ?? 'neutral'}</span></span>
                    <span className="text-xs text-gray-500">{new Date(analysis.created_at).toLocaleString()}</span>
                  </div>
                  <p className="text-gray-800 mt-2 whitespace-pre-line">{analysis.content ?? '—'}</p>
                </div>
              </div>
            ) : (
              <p className="text-gray-500">暂无分析数据</p>
            )}
          </section>

          {/* 智能评分 */}
          <section>
            <h4 className="text-lg font-semibold text-gray-900 mb-3">智能评分</h4>
            <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
              <div className="p-4 rounded-lg border">
                <p className="text-sm text-gray-600">技术面</p>
                <p className="text-2xl font-bold text-blue-700">{technical ? Math.round(technical.score) : '-'}</p>
                <p className="text-xs text-gray-500 mt-1">{technical?.details ?? '趋势+动能综合评分'}</p>
              </div>
              <div className="p-4 rounded-lg border">
                <p className="text-sm text-gray-600">估值面</p>
                <p className="text-2xl font-bold text-indigo-700">{valuation ? Math.round(valuation.score) : '-'}</p>
                <p className="text-xs text-gray-500 mt-1">{valuation?.details ?? 'PE/PB 安全边际'}</p>
              </div>
              <div className="p-4 rounded-lg border">
                <p className="text-sm text-gray-600">新闻情感</p>
                <p className="text-2xl font-bold text-purple-700">{sentiment ? Math.round(sentiment.score) : '-'}</p>
                <p className="text-xs text-gray-500 mt-1">{sentiment?.details ?? '近期新闻情绪'}</p>
              </div>
            </div>
          </section>

          {/* 全周期信号 */}
          <section>
            <h4 className="text-lg font-semibold text-gray-900 mb-3">全周期信号</h4>
            <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
              {[{label:'长线',sig:longSig},{label:'波段',sig:swingSig},{label:'短线',sig:shortSig}].map(({label,sig}) => (
                <div key={label} className="p-4 rounded-lg border">
                  <p className="text-sm text-gray-600 mb-1">{label}</p>
                  <p className="text-base font-medium">{sig?.recommendation ?? '—'}</p>
                  <div className="mt-2 text-xs text-gray-600 space-y-1">
                    <p>止损：{sig?.stop_loss ?? '—'}</p>
                    <p>止盈：{sig?.take_profit ?? '—'}</p>
                    <p>仓位：{fmtPct(sig?.position_pct)}</p>
                  </div>
                </div>
              ))}
            </div>
          </section>

          {/* 新闻快讯 */}
          <section>
            <div className="flex items-center justify-between mb-3">
              <h4 className="text-lg font-semibold text-gray-900">新闻快讯</h4>
              {onLoadMoreNews && (
                <button onClick={onLoadMoreNews} className="text-sm text-blue-700 hover:underline">查看全部</button>
              )}
            </div>
            {news && news.length > 0 ? (
              <ul className="space-y-2">
                {news.map(n => (
                  <li key={n.id} className="p-3 rounded-lg border flex items-start gap-3">
                    <span className={`px-2 py-0.5 rounded text-xs font-medium ${n.sentiment === 'positive' ? 'bg-green-100 text-green-700' : n.sentiment === 'negative' ? 'bg-red-100 text-red-700' : 'bg-gray-100 text-gray-700'}`}>{n.sentiment ?? 'neutral'}</span>
                    <div className="flex-1">
                      {n.url ? (
                        <a href={n.url} target="_blank" rel="noreferrer" className="text-gray-900 font-medium hover:underline">{n.headline}</a>
                      ) : (
                        <p className="text-gray-900 font-medium">{n.headline}</p>
                      )}
                      {n.content && (
                        <p className="text-sm text-gray-600 mt-1 line-clamp-2">{n.content}</p>
                      )}
                      <div className="flex items-center gap-3 mt-1">
                        <p className="text-xs text-gray-500">{new Date(n.published_at).toLocaleString()}</p>
                        {typeof n.sentiment_score === 'number' && (
                          <span className="text-xs text-gray-600">情绪分：{Math.round(n.sentiment_score * 100) / 100}</span>
                        )}
                      </div>
                    </div>
                  </li>
                ))}
              </ul>
            ) : (
              <p className="text-gray-500">暂无相关新闻</p>
            )}
          </section>
        </div>
      </div>
    </div>
  );
};
