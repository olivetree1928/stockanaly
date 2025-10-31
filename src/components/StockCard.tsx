import { TrendingUp, TrendingDown } from 'lucide-react';
import type { Stock } from '../lib/supabase';

interface StockCardProps {
  stock: Stock;
  onClick: () => void;
}

export function StockCard({ stock, onClick }: StockCardProps) {
  const isPositive = stock.price_change >= 0;
  const changeColor = isPositive ? 'text-red-600' : 'text-green-600';
  const bgColor = isPositive ? 'bg-red-50' : 'bg-green-50';

  const formatNumber = (num: number) => {
    if (num >= 100000000) {
      return `${(num / 100000000).toFixed(2)}亿`;
    }
    if (num >= 10000) {
      return `${(num / 10000).toFixed(2)}万`;
    }
    return num.toFixed(2);
  };

  return (
    <div
      onClick={onClick}
      className="bg-white rounded-lg shadow-sm hover:shadow-md transition-shadow cursor-pointer p-4 border border-gray-100"
    >
      <div className="flex justify-between items-start mb-3">
        <div>
          <h3 className="text-lg font-semibold text-gray-900">{stock.stock_name}</h3>
          <p className="text-sm text-gray-500">{stock.stock_code}</p>
        </div>
        <div className={`px-2 py-1 rounded text-xs font-medium ${bgColor} ${changeColor}`}>
          {stock.market}
        </div>
      </div>

      <div className="flex items-baseline gap-2 mb-3">
        <span className="text-2xl font-bold text-gray-900">
          ¥{stock.current_price.toFixed(2)}
        </span>
        <div className={`flex items-center gap-1 ${changeColor} text-sm font-medium`}>
          {isPositive ? <TrendingUp size={16} /> : <TrendingDown size={16} />}
          <span>{isPositive ? '+' : ''}{stock.price_change.toFixed(2)}</span>
          <span>({isPositive ? '+' : ''}{stock.price_change_percent.toFixed(2)}%)</span>
        </div>
      </div>

      <div className="grid grid-cols-2 gap-2 text-sm">
        <div>
          <p className="text-gray-500">成交量</p>
          <p className="font-medium text-gray-900">{formatNumber(stock.volume)}</p>
        </div>
        <div>
          <p className="text-gray-500">市值</p>
          <p className="font-medium text-gray-900">{formatNumber(stock.market_cap)}</p>
        </div>
        <div>
          <p className="text-gray-500">市盈率</p>
          <p className="font-medium text-gray-900">{stock.pe_ratio.toFixed(2)}</p>
        </div>
        <div>
          <p className="text-gray-500">更新时间</p>
          <p className="font-medium text-gray-900">
            {new Date(stock.updated_at).toLocaleTimeString('zh-CN', {
              hour: '2-digit',
              minute: '2-digit'
            })}
          </p>
        </div>
      </div>
    </div>
  );
}
