import { useState } from 'react';
import { supabase } from '../lib/supabase';

export function Login() {
  const [email, setEmail] = useState('test@example.com');
  const [password, setPassword] = useState('test234');
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const handleSignIn = async () => {
    setLoading(true);
    setError(null);
    setMessage(null);
    try {
      const { error: signInError } = await supabase.auth.signInWithPassword({ email, password });
      if (signInError) throw signInError;
      setMessage('登录成功');
    } catch (e: any) {
      setError(e?.message || '登录失败');
    } finally {
      setLoading(false);
    }
  };

  const handleCreateTestUser = async () => {
    setLoading(true);
    setError(null);
    setMessage(null);
    try {
      const { data, error: signUpError } = await supabase.auth.signUp({ email, password });
      if (signUpError) throw signUpError;
      if (data?.session) {
        setMessage('测试用户创建并自动登录成功');
      } else {
        setMessage('测试用户创建成功。如启用邮箱确认，请在邮箱中确认后再登录。');
      }
    } catch (e: any) {
      if (typeof e?.message === 'string' && e.message.includes('registered')) {
        setError('测试邮箱已存在。如之前设置过其他密码，请输入原密码或更换邮箱创建新用户。');
      } else {
        setError(e?.message || '创建测试用户失败');
      }
    } finally {
      setLoading(false);
    }
  };

  const handleSignInTestUser = async () => {
    const testEmail = 'test@example.com';
    const testPassword = 'test234';
    setEmail(testEmail);
    setPassword(testPassword);
    setLoading(true);
    setError(null);
    setMessage(null);
    try {
      // 先尝试登录
      let { error: signInError } = await supabase.auth.signInWithPassword({ email: testEmail, password: testPassword });
      if (signInError) {
        // 登录失败则尝试创建用户
        const { data, error: signUpError } = await supabase.auth.signUp({ email: testEmail, password: testPassword });
        if (signUpError) {
          // 若已存在用户，提示用户可能是旧密码导致
          if (typeof signUpError.message === 'string' && signUpError.message.includes('registered')) {
            throw new Error('测试邮箱已存在。如之前设置过其他密码，请输入原密码或更换邮箱创建新用户。');
          }
          throw signUpError;
        }
        // 如果未启用邮箱确认，signUp 会返回 session
        if (data?.session) {
          setMessage('测试用户创建并自动登录成功');
          return;
        }
        // 已创建但需要邮箱确认时，再次尝试登录（大多数情况下仍会失败）
        ({ error: signInError } = await supabase.auth.signInWithPassword({ email: testEmail, password: testPassword }));
        if (signInError) {
          throw new Error('测试用户已创建，但需要邮箱确认。请在 Supabase Auth 关闭 "Confirm email" 或在邮箱中确认后再登录。');
        }
      }
      setMessage('登录成功');
    } catch (e: any) {
      setError(e?.message || '登录失败');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-gray-50 to-gray-100">
      <div className="w-full max-w-md bg-white rounded-xl shadow-lg border border-gray-200 p-6">
        <h1 className="text-3xl font-bold text-gray-900 mb-2 text-center">A股智能分析系统</h1>
        <h1 className="text-2xl font-bold text-gray-900 mb-4">登录</h1>
        <p className="text-sm text-gray-600 mb-6">请输入邮箱与密码，或使用测试账号。</p>

        <label className="block mb-2 text-sm font-medium text-gray-700">邮箱</label>
        <input
          type="email"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500 mb-4"
          placeholder="you@example.com"
        />

        <label className="block mb-2 text-sm font-medium text-gray-700">密码</label>
        <input
          type="password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500 mb-6"
          placeholder="请输入密码"
        />

        <div className="flex flex-col gap-3">
          <button
            onClick={handleSignIn}
            disabled={loading}
            className="w-full px-4 py-2 rounded-lg bg-gradient-to-r from-blue-600 to-indigo-600 text-white font-medium disabled:opacity-50"
          >
            {loading ? '处理中...' : '登录'}
          </button>
          <button
            onClick={handleSignInTestUser}
            disabled={loading}
            className="w-full px-4 py-2 rounded-lg bg-blue-50 text-blue-700 font-medium border border-blue-200 disabled:opacity-50"
          >
            使用测试账号登录 (test@example.com)
          </button>
          <button
            onClick={handleCreateTestUser}
            disabled={loading}
            className="w-full px-4 py-2 rounded-lg bg-gray-50 text-gray-800 font-medium border border-gray-200 disabled:opacity-50"
          >
            一键创建测试用户
          </button>
        </div>

        {message && <p className="mt-4 text-sm text-green-600">{message}</p>}
        {error && <p className="mt-4 text-sm text-red-600">{error}</p>}

        <p className="mt-6 text-xs text-gray-500">
          提示：如启用邮箱确认，请在 Supabase Auth 设置中关闭 "Confirm email" 以便本地测试，或在邮箱中确认后再登录。
        </p>
      </div>
    </div>
  );
}