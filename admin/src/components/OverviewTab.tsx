'use client';

import {
  CheckCircle2,
  Coins,
  CreditCard,
  Film,
  HardDrive,
  IndianRupee,
  PlaySquare,
  TicketCheck,
  Users,
} from 'lucide-react';

interface OverviewProps {
  overview: any;
  rewardsAnalytics: any;
}

export function OverviewTab({ overview, rewardsAnalytics }: OverviewProps) {
  if (!overview) {
    return (
      <div className="rounded-xl border border-zinc-800 bg-charcoal p-8 text-zinc-400">
        Loading platform analytics...
      </div>
    );
  }

  const { kpis, capabilities } = overview;

  const cards = [
    {
      label: 'Registered Users',
      value: kpis.usersTotal,
      sub: `${kpis.usersActive} active`,
      icon: Users,
    },
    {
      label: 'Published Dramas',
      value: `${kpis.seriesPublished} / ${kpis.seriesTotal}`,
      sub: `${kpis.episodesTotal} total episodes`,
      icon: Film,
    },
    {
      label: 'Uploaded Video Assets',
      value: kpis.videoAssetsReady,
      sub: `${Number(kpis.totalViews).toLocaleString('en-IN')} views`,
      icon: PlaySquare,
    },
    {
      label: 'Gross Verified Revenue',
      value: `₹${Number(kpis.grossRevenueInr).toLocaleString('en-IN')}`,
      sub: `₹${Number(kpis.refundedInr).toLocaleString('en-IN')} refunded`,
      icon: IndianRupee,
    },
    {
      label: 'Active Memberships',
      value: kpis.activeSubscriptions,
      sub: `${kpis.activeSeriesPasses} active 24h ₹2 passes`,
      icon: CreditCard,
    },
    {
      label: 'Rewarded Ads Today (IST)',
      value: kpis.rewardedAdsToday,
      sub: `${kpis.rewardedAdsTotal} lifetime ad unlocks`,
      icon: CheckCircle2,
    },
    {
      label: 'Coins Circulating',
      value: rewardsAnalytics?.coinsCirculating ?? 0,
      sub: `${rewardsAnalytics?.totalReferrals ?? 0} completed referrals`,
      icon: Coins,
    },
    {
      label: 'Open Support Tickets',
      value: kpis.openTickets,
      sub: 'User assistance queue',
      icon: TicketCheck,
    },
  ];

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {cards.map((c) => {
          const Icon = c.icon;
          return (
            <div
              key={c.label}
              className="rounded-xl border border-zinc-800/80 bg-charcoal p-5 shadow-lg transition hover:border-gold/40"
            >
              <div className="flex items-center justify-between">
                <span className="text-xs font-medium uppercase tracking-wider text-zinc-400">
                  {c.label}
                </span>
                <Icon className="h-4 w-4 text-gold" />
              </div>
              <div className="mt-3 text-2xl font-bold text-white">{c.value}</div>
              <div className="mt-1 text-xs text-zinc-400">{c.sub}</div>
            </div>
          );
        })}
      </div>

      <div className="rounded-xl border border-zinc-800 bg-charcoal p-6">
        <div className="flex items-center gap-2 text-sm font-semibold text-gold">
          <HardDrive className="h-4 w-4" />
          Runtime Infrastructure & Free-Tier Mode Status
        </div>
        <div className="mt-4 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-5">
          <div className="rounded-lg bg-obsidian p-3">
            <div className="text-xs text-zinc-400">Database Engine</div>
            <div className="mt-1 font-mono text-sm font-semibold text-white">
              {capabilities.dbMode}
            </div>
          </div>
          <div className="rounded-lg bg-obsidian p-3">
            <div className="text-xs text-zinc-400">Media Storage</div>
            <div className="mt-1 font-mono text-sm font-semibold text-white">
              {capabilities.storageMode}
            </div>
          </div>
          <div className="rounded-lg bg-obsidian p-3">
            <div className="text-xs text-zinc-400">Razorpay Mode</div>
            <div className="mt-1 font-mono text-sm font-semibold text-gold">
              {capabilities.razorpayMode}
            </div>
          </div>
          <div className="rounded-lg bg-obsidian p-3">
            <div className="text-xs text-zinc-400">FFmpeg Transcoder</div>
            <div className="mt-1 font-mono text-sm font-semibold text-white">
              {capabilities.ffmpegAvailable
                ? 'Detected (HLS enabled)'
                : 'Not installed (HTTP 206 MP4 active)'}
            </div>
          </div>
          <div className="rounded-lg bg-obsidian p-3">
            <div className="text-xs text-zinc-400">Max Single Upload</div>
            <div className="mt-1 font-mono text-sm font-semibold text-white">
              {capabilities.maxVideoUploadMb} MB
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
