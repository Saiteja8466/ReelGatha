'use client';

import {
  BarChart3,
  Clapperboard,
  CreditCard,
  LogOut,
  RefreshCw,
  ShieldCheck,
  Sliders,
  Users,
} from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { DramasTab } from '@/components/DramasTab';
import {
  MonetizationTab,
  OperationsTab,
  UsersTab,
} from '@/components/MonetizationUsersTab';
import { OverviewTab } from '@/components/OverviewTab';
import {
  adminApi,
  API_BASE_URL,
  clearStoredTokens,
  getStoredAccessToken,
} from '@/lib/api';

type TabKey = 'overview' | 'dramas' | 'users' | 'monetization' | 'operations';

export default function AdminDashboardPage() {
  const [authChecking, setAuthChecking] = useState(true);
  const [adminUser, setAdminUser] = useState<any | null>(null);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loginError, setLoginError] = useState<string | null>(null);
  const [loginBusy, setLoginBusy] = useState(false);

  const [tab, setTab] = useState<TabKey>('overview');
  const [loadingData, setLoadingData] = useState(false);
  const [toast, setToast] = useState<{ msg: string; isError?: boolean } | null>(null);

  const [overview, setOverview] = useState<any>(null);
  const [rewardsAnalytics, setRewardsAnalytics] = useState<any>(null);
  const [seriesList, setSeriesList] = useState<any[]>([]);
  const [genres, setGenres] = useState<any[]>([]);
  const [plans, setPlans] = useState<any[]>([]);
  const [users, setUsers] = useState<any[]>([]);
  const [transactions, setTransactions] = useState<any[]>([]);
  const [subscriptions, setSubscriptions] = useState<any[]>([]);
  const [tickets, setTickets] = useState<any[]>([]);

  const showToast = useCallback((msg: string, isError = false) => {
    setToast({ msg, isError });
    setTimeout(() => setToast(null), 5000);
  }, []);

  const loadAll = useCallback(async () => {
    setLoadingData(true);
    try {
      const [
        ov,
        rw,
        sr,
        gn,
        pl,
        us,
        tx,
        sb,
        tk,
      ] = await Promise.all([
        adminApi.overview(),
        adminApi.getRewardsAnalytics(),
        adminApi.listSeries().catch(() => ({ items: [] })),
        adminApi.listGenres(),
        adminApi.listPlans(),
        adminApi.listUsers(),
        adminApi.listTransactions().catch(() => ({ transactions: [] })),
        adminApi.listSubscriptions().catch(() => ({ subscriptions: [] })),
        adminApi.listSupportTickets().catch(() => ({ tickets: [] })),
      ]);
      setOverview(ov);
      setRewardsAnalytics(rw);
      setSeriesList(sr.items);
      setGenres(gn.genres);
      setPlans(pl.plans);
      setUsers(us.users);
      setTransactions(tx.transactions);
      setSubscriptions(sb.subscriptions);
      setTickets(tk.tickets);
    } catch (err: any) {
      showToast(err.message || 'Failed to sync dashboard data', true);
    } finally {
      setLoadingData(false);
    }
  }, [showToast]);

  useEffect(() => {
    async function restoreSession() {
      const token = getStoredAccessToken();
      if (!token) {
        setAuthChecking(false);
        return;
      }
      try {
        const me = await adminApi.me();
        if (me.user?.adminRole) {
          setAdminUser(me.user);
          await loadAll();
        } else {
          clearStoredTokens();
        }
      } catch {
        clearStoredTokens();
      } finally {
        setAuthChecking(false);
      }
    }
    void restoreSession();
  }, [loadAll]);

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault();
    setLoginBusy(true);
    setLoginError(null);
    try {
      const res = await adminApi.login(email, password);
      setAdminUser(res.user);
      await loadAll();
    } catch (err: any) {
      setLoginError(err.message || 'Login failed');
    } finally {
      setLoginBusy(false);
    }
  }

  if (authChecking) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-obsidian text-zinc-400">
        Verifying ReelGatha Admin Console session...
      </div>
    );
  }

  if (!adminUser) {
    return (
      <main className="flex min-h-screen items-center justify-center bg-obsidian px-4">
        <form
          onSubmit={handleLogin}
          className="w-full max-w-md rounded-2xl border border-zinc-800 bg-charcoal p-8 shadow-2xl space-y-5"
        >
          <div className="space-y-1">
            <div className="inline-flex items-center gap-2 rounded-full bg-gold/10 px-3 py-1 text-xs font-semibold text-gold">
              <ShieldCheck className="h-3.5 w-3.5" /> REELGATHA STUDIO CONSOLE
            </div>
            <h1 className="text-2xl font-bold text-white pt-2">Administrator Sign In</h1>
            <p className="text-xs text-zinc-400">
              Sign in with your administrator credentials configured via{' '}
              <code>ADMIN_BOOTSTRAP_EMAIL</code> in backend <code>.env</code>.
            </p>
          </div>

          {loginError && (
            <div className="rounded-lg border border-red-500/40 bg-red-500/10 px-3 py-2 text-xs text-red-300">
              {loginError}
            </div>
          )}

          <div className="space-y-3">
            <input
              type="email"
              required
              placeholder="Admin email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3.5 py-2.5 text-sm text-white focus:border-gold focus:outline-none"
            />
            <input
              type="password"
              required
              placeholder="Password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3.5 py-2.5 text-sm text-white focus:border-gold focus:outline-none"
            />
          </div>

          <button
            type="submit"
            disabled={loginBusy}
            className="w-full rounded-lg bg-gold py-2.5 text-sm font-bold text-obsidian hover:bg-goldMuted disabled:opacity-50"
          >
            {loginBusy ? 'Signing In...' : 'Enter Admin Studio'}
          </button>

          <p className="text-[11px] text-zinc-500 text-center">
            Connected Backend: <code>{API_BASE_URL}</code>
          </p>
        </form>
      </main>
    );
  }

  const navItems: Array<{ key: TabKey; label: string; icon: any }> = [
    { key: 'overview', label: 'Analytics Overview', icon: BarChart3 },
    { key: 'dramas', label: 'Dramas & Video Uploads', icon: Clapperboard },
    { key: 'users', label: 'Users & Wallets', icon: Users },
    { key: 'monetization', label: 'Razorpay & Plans', icon: CreditCard },
    { key: 'operations', label: 'Categories & Support', icon: Sliders },
  ];

  return (
    <div className="min-h-screen bg-obsidian text-zinc-100 flex flex-col lg:flex-row">
      <aside className="w-full border-b border-zinc-800 bg-charcoal p-4 lg:w-64 lg:border-b-0 lg:border-r lg:min-h-screen flex flex-col justify-between">
        <div className="space-y-6">
          <div className="px-2">
            <div className="text-lg font-extrabold tracking-widest text-gold">REELGATHA</div>
            <div className="text-[11px] text-zinc-400">Every Reel Has a Story • Studio</div>
          </div>

          <nav className="flex gap-2 overflow-x-auto lg:flex-col">
            {navItems.map((item) => {
              const Icon = item.icon;
              const active = tab === item.key;
              return (
                <button
                  key={item.key}
                  onClick={() => setTab(item.key)}
                  className={`flex items-center gap-2.5 whitespace-nowrap rounded-lg px-3 py-2.5 text-xs font-semibold transition ${
                    active
                      ? 'bg-gold text-obsidian shadow'
                      : 'text-zinc-300 hover:bg-zinc-800'
                  }`}
                >
                  <Icon className="h-4 w-4" />
                  {item.label}
                </button>
              );
            })}
          </nav>
        </div>

        <div className="hidden lg:block border-t border-zinc-800 pt-4 space-y-3">
          <div className="px-2 text-xs">
            <div className="font-semibold text-white truncate">{adminUser.fullName}</div>
            <div className="text-zinc-400 truncate">{adminUser.email}</div>
            <span className="mt-1 inline-block rounded bg-gold/15 px-2 py-0.5 text-[10px] font-bold uppercase text-gold">
              {adminUser.adminRole}
            </span>
          </div>
          <button
            onClick={() => {
              clearStoredTokens();
              setAdminUser(null);
            }}
            className="flex w-full items-center gap-2 rounded-lg border border-zinc-700 px-3 py-2 text-xs text-zinc-300 hover:border-red-500/50 hover:text-red-300"
          >
            <LogOut className="h-3.5 w-3.5" /> Sign Out
          </button>
        </div>
      </aside>

      <main className="flex-1 p-5 lg:p-8 space-y-6">
        <header className="flex flex-wrap items-center justify-between gap-4 border-b border-zinc-800 pb-4">
          <div>
            <h1 className="text-xl font-bold text-white">
              {navItems.find((n) => n.key === tab)?.label}
            </h1>
            <p className="text-xs text-zinc-400">API Target: {API_BASE_URL}</p>
          </div>
          <div className="flex items-center gap-2">
            <button
              onClick={() => loadAll()}
              disabled={loadingData}
              className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-charcoal px-3 py-2 text-xs font-medium text-zinc-200 hover:border-gold"
            >
              <RefreshCw className={`h-3.5 w-3.5 ${loadingData ? 'animate-spin' : ''}`} />
              Refresh
            </button>
            <button
              onClick={() => {
                clearStoredTokens();
                setAdminUser(null);
              }}
              className="lg:hidden rounded-lg border border-zinc-700 px-3 py-2 text-xs text-zinc-300"
            >
              Sign Out
            </button>
          </div>
        </header>

        {toast && (
          <div
            className={`rounded-xl border px-4 py-3 text-xs font-medium ${
              toast.isError
                ? 'border-red-500/40 bg-red-500/10 text-red-200'
                : 'border-emerald-500/40 bg-emerald-500/10 text-emerald-200'
            }`}
          >
            {toast.msg}
          </div>
        )}

        {tab === 'overview' && (
          <OverviewTab overview={overview} rewardsAnalytics={rewardsAnalytics} />
        )}
        {tab === 'dramas' && (
          <DramasTab
            seriesList={seriesList}
            genres={genres}
            onRefresh={loadAll}
            onToast={showToast}
          />
        )}
        {tab === 'users' && (
          <UsersTab users={users} onRefresh={loadAll} onToast={showToast} />
        )}
        {tab === 'monetization' && (
          <MonetizationTab
            transactions={transactions}
            subscriptions={subscriptions}
            plans={plans}
            onRefresh={loadAll}
            onToast={showToast}
          />
        )}
        {tab === 'operations' && (
          <OperationsTab
            genres={genres}
            tickets={tickets}
            onRefresh={loadAll}
            onToast={showToast}
          />
        )}
      </main>
    </div>
  );
}
