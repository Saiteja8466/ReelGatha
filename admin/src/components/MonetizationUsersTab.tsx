'use client';

import { useState } from 'react';
import { adminApi } from '@/lib/api';

export function UsersTab({
  users,
  onRefresh,
  onToast,
}: {
  users: any[];
  onRefresh: () => Promise<void>;
  onToast: (msg: string, isError?: boolean) => void;
}) {
  return (
    <div className="rounded-xl border border-zinc-800 bg-charcoal overflow-hidden">
      <div className="border-b border-zinc-800 px-5 py-3 flex items-center justify-between">
        <span className="text-sm font-semibold text-white">
          Registered Users ({users.length})
        </span>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-left text-xs">
          <thead className="bg-obsidian text-zinc-400 uppercase">
            <tr>
              <th className="px-4 py-3">User</th>
              <th className="px-4 py-3">Lang</th>
              <th className="px-4 py-3">Coins</th>
              <th className="px-4 py-3">Admin Role</th>
              <th className="px-4 py-3">Status</th>
              <th className="px-4 py-3">Actions</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-zinc-800">
            {users.map((u) => (
              <tr key={u.id} className="hover:bg-zinc-900/40">
                <td className="px-4 py-3">
                  <div className="font-semibold text-white">{u.fullName}</div>
                  <div className="text-zinc-400">{u.email}</div>
                </td>
                <td className="px-4 py-3 uppercase text-zinc-300">{u.preferredLanguage}</td>
                <td className="px-4 py-3 font-semibold text-gold">{u.walletBalanceCoins}</td>
                <td className="px-4 py-3">
                  <span className="rounded bg-zinc-800 px-2 py-0.5 text-zinc-200">
                    {u.adminRole || 'viewer'}
                  </span>
                </td>
                <td className="px-4 py-3">
                  <span
                    className={`rounded px-2 py-0.5 font-semibold ${
                      u.isActive
                        ? 'bg-emerald-500/20 text-emerald-300'
                        : 'bg-red-500/20 text-red-300'
                    }`}
                  >
                    {u.isActive ? 'active' : 'disabled'}
                  </span>
                </td>
                <td className="px-4 py-3 flex gap-2">
                  <button
                    onClick={async () => {
                      try {
                        await adminApi.updateUser(u.id, { walletCreditCoins: 30, walletReason: 'Admin bonus gift' });
                        onToast(`Credited +30 coins to ${u.fullName}.`);
                        await onRefresh();
                      } catch (err: any) {
                        onToast(err.message, true);
                      }
                    }}
                    className="rounded border border-gold/40 px-2 py-1 text-gold hover:bg-gold/10"
                  >
                    +30 Coins
                  </button>
                  <button
                    onClick={async () => {
                      try {
                        await adminApi.updateUser(u.id, { isActive: !u.isActive });
                        onToast(`Updated account active status.`);
                        await onRefresh();
                      } catch (err: any) {
                        onToast(err.message, true);
                      }
                    }}
                    className="rounded border border-zinc-700 px-2 py-1 text-zinc-300 hover:border-red-400"
                  >
                    {u.isActive ? 'Disable' : 'Enable'}
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

export function MonetizationTab({
  transactions,
  subscriptions,
  plans,
  onRefresh,
  onToast,
}: {
  transactions: any[];
  subscriptions: any[];
  plans: any[];
  onRefresh: () => Promise<void>;
  onToast: (msg: string, isError?: boolean) => void;
}) {
  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-zinc-800 bg-charcoal p-5">
        <h3 className="text-sm font-semibold text-gold mb-4">Membership Plans (INR)</h3>
        <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
          {plans.map((p) => (
            <div key={p.id} className="rounded-lg border border-zinc-700 bg-obsidian p-4 space-y-2">
              <div className="flex items-center justify-between">
                <span className="font-bold text-white">{p.name}</span>
                <span className="text-gold font-bold">₹{(p.price_paise / 100).toFixed(0)}</span>
              </div>
              <div className="text-xs text-zinc-400">
                Code: <code>{p.code}</code> • {p.billing_cycle_days} days
              </div>
              <p className="text-xs text-zinc-300">{p.description}</p>
            </div>
          ))}
        </div>
      </div>

      <div className="rounded-xl border border-zinc-800 bg-charcoal overflow-hidden">
        <div className="border-b border-zinc-800 px-5 py-3 text-sm font-semibold text-white">
          Razorpay & Billing Transactions ({transactions.length})
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-obsidian text-zinc-400 uppercase">
              <tr>
                <th className="px-4 py-3">User</th>
                <th className="px-4 py-3">Type / Product</th>
                <th className="px-4 py-3">Amount</th>
                <th className="px-4 py-3">Order ID</th>
                <th className="px-4 py-3">Status</th>
                <th className="px-4 py-3">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-zinc-800">
              {transactions.map((t) => (
                <tr key={t.id}>
                  <td className="px-4 py-3">
                    <div className="font-medium text-white">{t.userName}</div>
                    <div className="text-zinc-400">{t.userEmail}</div>
                  </td>
                  <td className="px-4 py-3">
                    <div className="text-white">{t.transaction_type}</div>
                    <div className="text-zinc-400">{t.product_id}</div>
                  </td>
                  <td className="px-4 py-3 font-bold text-gold">₹{t.amountInr}</td>
                  <td className="px-4 py-3 font-mono text-zinc-400">
                    {t.razorpay_order_id || t.provider_transaction_id}
                  </td>
                  <td className="px-4 py-3">
                    <span
                      className={`rounded px-2 py-0.5 font-semibold uppercase ${
                        t.status === 'verified'
                          ? 'bg-emerald-500/20 text-emerald-300'
                          : t.status === 'refunded' || t.status === 'chargeback'
                          ? 'bg-red-500/20 text-red-300'
                          : 'bg-zinc-700 text-zinc-300'
                      }`}
                    >
                      {t.status} {t.isSandbox ? '(test)' : ''}
                    </span>
                  </td>
                  <td className="px-4 py-3 flex flex-wrap gap-2">
                    {t.status === 'pending' && (
                      <button
                        onClick={async () => {
                          try {
                            const res = await adminApi.reconcileTransaction(t.id);
                            onToast(res.message);
                            await onRefresh();
                          } catch (err: any) {
                            onToast(err.message, true);
                          }
                        }}
                        className="rounded border border-gold/40 px-2.5 py-1 text-gold hover:bg-gold/10"
                      >
                        Reconcile
                      </button>
                    )}
                    {t.status === 'verified' && (
                      <button
                        onClick={async () => {
                          if (!window.confirm('Mark refunded and immediately revoke pass/subscription access?')) return;
                          try {
                            await adminApi.refundTransaction(t.id, 'refunded', 'Admin dashboard refund');
                            onToast('Transaction refunded and entitlement revoked.');
                            await onRefresh();
                          } catch (err: any) {
                            onToast(err.message, true);
                          }
                        }}
                        className="rounded border border-red-500/40 px-2.5 py-1 text-red-300 hover:bg-red-500/15"
                      >
                        Refund & Revoke
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      <div className="rounded-xl border border-zinc-800 bg-charcoal overflow-hidden">
        <div className="border-b border-zinc-800 px-5 py-3 text-sm font-semibold text-white">
          Subscriptions ({subscriptions.length})
        </div>
        <div className="divide-y divide-zinc-800">
          {subscriptions.map((s) => (
            <div key={s.id} className="p-4 flex flex-wrap justify-between gap-2 text-xs">
              <div>
                <span className="font-semibold text-white">{s.userName}</span> ({s.userEmail}) —{' '}
                <code className="text-gold">{s.plan_code}</code>
              </div>
              <div className="text-zinc-400">
                Status: <strong className="text-white uppercase">{s.status}</strong> • Ends:{' '}
                {s.current_period_end}
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

export function OperationsTab({
  genres,
  tickets,
  onRefresh,
  onToast,
}: {
  genres: any[];
  tickets: any[];
  onRefresh: () => Promise<void>;
  onToast: (msg: string, isError?: boolean) => void;
}) {
  const [genreName, setGenreName] = useState('');

  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-zinc-800 bg-charcoal p-5 space-y-4">
        <h3 className="text-sm font-semibold text-gold">Categories / Genres ({genres.length})</h3>
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            try {
              await adminApi.createGenre({ nameEn: genreName });
              setGenreName('');
              onToast('Genre added.');
              await onRefresh();
            } catch (err: any) {
              onToast(err.message, true);
            }
          }}
          className="flex gap-2 max-w-md"
        >
          <input
            required
            placeholder="Add category (e.g. Sci-Fi)"
            value={genreName}
            onChange={(e) => setGenreName(e.target.value)}
            className="flex-1 rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-xs text-white"
          />
          <button className="rounded-lg bg-gold px-4 py-2 text-xs font-semibold text-obsidian">
            Add Category
          </button>
        </form>
        <div className="flex flex-wrap gap-2">
          {genres.map((g) => (
            <span
              key={g.id}
              className="rounded-full border border-zinc-700 bg-obsidian px-3 py-1 text-xs text-zinc-200"
            >
              {g.name_en} ({g.slug})
            </span>
          ))}
        </div>
      </div>

      <div className="rounded-xl border border-zinc-800 bg-charcoal p-5 space-y-4">
        <h3 className="text-sm font-semibold text-gold">Support Tickets ({tickets.length})</h3>
        {tickets.length === 0 ? (
          <p className="text-xs text-zinc-400">No support requests submitted yet.</p>
        ) : (
          <div className="space-y-3">
            {tickets.map((t) => (
              <div key={t.id} className="rounded-lg border border-zinc-800 bg-obsidian p-4 space-y-2">
                <div className="flex items-center justify-between text-xs">
                  <span className="font-semibold text-white">
                    [{t.category}] {t.subject}
                  </span>
                  <span className="rounded bg-gold/20 px-2 py-0.5 text-gold uppercase">
                    {t.status}
                  </span>
                </div>
                <p className="text-xs text-zinc-300">{t.description}</p>
                <div className="flex items-center justify-between text-[11px] text-zinc-500">
                  <span>
                    {t.userName} ({t.userEmail})
                  </span>
                  {t.status !== 'resolved' && (
                    <button
                      onClick={async () => {
                        const reply = window.prompt('Admin reply:', t.admin_reply || 'Resolved by ReelGatha Support.');
                        if (reply === null) return;
                        await adminApi.updateSupportTicket(t.id, { status: 'resolved', adminReply: reply });
                        onToast('Ticket marked resolved.');
                        await onRefresh();
                      }}
                      className="rounded border border-emerald-500/40 px-2.5 py-1 text-emerald-300"
                    >
                      Reply & Resolve
                    </button>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
