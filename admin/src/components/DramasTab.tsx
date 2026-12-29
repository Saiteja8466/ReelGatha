'use client';

import {
  ArrowLeft,
  Check,
  Film,
  ImagePlus,
  Layers,
  Play,
  Plus,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import { useState } from 'react';
import { adminApi } from '@/lib/api';

interface DramasTabProps {
  seriesList: any[];
  genres: any[];
  onRefresh: () => Promise<void>;
  onToast: (msg: string, isError?: boolean) => void;
}

export function DramasTab({
  seriesList,
  genres,
  onRefresh,
  onToast,
}: DramasTabProps) {
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [detail, setDetail] = useState<{
    series: any;
    seasons: any[];
    episodes: any[];
  } | null>(null);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [showEditModal, setShowEditModal] = useState(false);
  const [uploadProgress, setUploadProgress] = useState<number | null>(null);
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [confirmDeleteSeriesId, setConfirmDeleteSeriesId] = useState<string | null>(null);

  // Edit Drama State
  const [editTitle, setEditTitle] = useState('');
  const [editDesc, setEditDesc] = useState('');
  const [editFreeEps, setEditFreeEps] = useState(6);
  const [editPriceInr, setEditPriceInr] = useState(2);
  const [editFeatured, setEditFeatured] = useState(false);
  const [editTrending, setEditTrending] = useState(false);

  // Season State
  const [newSeasonTitle, setNewSeasonTitle] = useState('');
  const [newSeasonNum, setNewSeasonNum] = useState('2');
  const [selectedSeasonId, setSelectedSeasonId] = useState<string>('all');
  const [epTargetSeasonId, setEpTargetSeasonId] = useState<string>('');
  const [epReleaseDate, setEpReleaseDate] = useState('');

  // Create Drama Form State
  const [title, setTitle] = useState('');
  const [titleTe, setTitleTe] = useState('');
  const [titleHi, setTitleHi] = useState('');
  const [description, setDescription] = useState('');
  const [genreId, setGenreId] = useState(genres[0]?.id || 'genre_drama');
  const [language, setLanguage] = useState<'en' | 'te' | 'hi'>('te');
  const [freeEpisodes, setFreeEpisodes] = useState(6);
  const [seriesPriceInr, setSeriesPriceInr] = useState(2);
  const [castLine, setCastLine] = useState('');

  // Episode Form State
  const [epTitle, setEpTitle] = useState('');
  const [epDesc, setEpDesc] = useState('');
  const [epNumber, setEpNumber] = useState('');
  const [epDuration, setEpDuration] = useState(95);
  const [epAccessRule, setEpAccessRule] = useState<'free' | 'standard' | 'premium_only'>(
    'standard',
  );
  const [epPublishStatus, setEpPublishStatus] = useState<'draft' | 'published'>('published');
  const [hlsTargetEpId, setHlsTargetEpId] = useState<string | null>(null);
  const [hlsUrlInput, setHlsUrlInput] = useState('');

  async function openDetail(seriesId: string) {
    try {
      const res = await adminApi.getSeriesDetail(seriesId);
      setSelectedId(seriesId);
      setDetail(res);
      setSelectedSeasonId('all');
      setEpTargetSeasonId(res.seasons[0]?.id || '');
      setNewSeasonNum(String((res.seasons?.length ?? 1) + 1));
    } catch (err: any) {
      onToast(err.message || 'Failed to load drama details', true);
    }
  }

  function openEditModal(series: any) {
    setEditTitle(series.title || '');
    setEditDesc(series.description || '');
    setEditFreeEps(Number(series.free_episode_count ?? 6));
    setEditPriceInr(Number((series.series_price_paise ?? 200) / 100));
    setEditFeatured(Boolean(series.is_featured));
    setEditTrending(Boolean(series.is_trending));
    setShowEditModal(true);
  }

  async function handleSaveDramaEdits(e: React.FormEvent) {
    e.preventDefault();
    if (!detail) return;
    try {
      await adminApi.updateSeries(detail.series.id, {
        title: editTitle,
        description: editDesc,
        freeEpisodeCount: editFreeEps,
        seriesPricePaise: Math.round(editPriceInr * 100),
        isFeatured: editFeatured,
        isTrending: editTrending,
      });
      setShowEditModal(false);
      onToast('Drama metadata updated.');
      await openDetail(detail.series.id);
      await onRefresh();
    } catch (err: any) {
      onToast(err.message || 'Failed to update drama', true);
    }
  }

  async function handleCreateSeason(e: React.FormEvent) {
    e.preventDefault();
    if (!detail) return;
    try {
      await adminApi.createSeason(detail.series.id, {
        seasonNumber: Number(newSeasonNum || detail.seasons.length + 1),
        title: newSeasonTitle.trim() || `Season ${newSeasonNum || detail.seasons.length + 1}`,
      });
      setNewSeasonTitle('');
      onToast('Season added to series.');
      await openDetail(detail.series.id);
    } catch (err: any) {
      onToast(err.message || 'Failed to create season', true);
    }
  }

  async function handleCreateDrama(e: React.FormEvent) {
    e.preventDefault();
    try {
      const castInfo = castLine
        .split(',')
        .map((c) => c.trim())
        .filter(Boolean)
        .map((entry) => {
          const [name, role] = entry.split(':').map((s) => s.trim());
          return { name, role: role || 'Cast', characterName: '' };
        });

      const created = await adminApi.createSeries({
        title,
        titleTe,
        titleHi,
        description,
        genreId,
        language,
        freeEpisodeCount: freeEpisodes,
        seriesPricePaise: Math.round(seriesPriceInr * 100),
        castInfo,
        publicationStatus: 'draft',
      });

      setShowCreateModal(false);
      setTitle('');
      setTitleTe('');
      setTitleHi('');
      setDescription('');
      setCastLine('');
      onToast('Drama created in Draft. Upload artwork & episodes next!');
      await onRefresh();
      await openDetail(created.series.id);
    } catch (err: any) {
      onToast(err.message || 'Failed to create drama', true);
    }
  }

  async function handleTogglePublish(series: any) {
    const nextStatus =
      series.publication_status === 'published' ? 'draft' : 'published';
    try {
      await adminApi.updateSeries(series.id, { publicationStatus: nextStatus });
      onToast(`Drama marked ${nextStatus}.`);
      await onRefresh();
      if (selectedId === series.id) {
        await openDetail(series.id);
      }
    } catch (err: any) {
      onToast(err.message || 'Status update failed', true);
    }
  }

  async function handleDeleteSeries(seriesId: string) {
    try {
      const res = await adminApi.deleteSeries(seriesId);
      setConfirmDeleteSeriesId(null);
      if (res.archived) {
        onToast(
          res.message ||
            'Archived instead of deleting to protect payment history.',
        );
      } else {
        onToast('Drama deleted permanently.');
      }
      if (selectedId === seriesId) {
        setSelectedId(null);
        setDetail(null);
      }
      await onRefresh();
    } catch (err: any) {
      onToast(err.message || 'Delete failed', true);
    }
  }

  async function handleUploadImage(
    kind: 'poster' | 'banner',
    seriesId: string,
    file?: File,
  ) {
    if (!file) return;
    try {
      if (kind === 'poster') {
        await adminApi.uploadPoster(seriesId, file);
      } else {
        await adminApi.uploadBanner(seriesId, file);
      }
      onToast(`Uploaded ${kind} successfully.`);
      await openDetail(seriesId);
      await onRefresh();
    } catch (err: any) {
      onToast(err.message || 'Image upload failed', true);
    }
  }

  async function handleCreateEpisode(e: React.FormEvent) {
    e.preventDefault();
    if (!detail) return;
    try {
      await adminApi.createEpisode(detail.series.id, {
        episodeNumber: epNumber ? Number(epNumber) : undefined,
        title: epTitle,
        description: epDesc,
        durationSeconds: epDuration,
        accessRule: epAccessRule,
        publicationStatus: epPublishStatus,
        releaseDate: epReleaseDate || undefined,
        seasonId: epTargetSeasonId || detail.seasons[0]?.id,
      });
      setEpTitle('');
      setEpDesc('');
      setEpNumber('');
      onToast('Episode added.');
      await openDetail(detail.series.id);
      await onRefresh();
    } catch (err: any) {
      onToast(err.message || 'Failed to add episode', true);
    }
  }

  async function handleUploadVideo(episode: any, file?: File) {
    if (!file || !detail) return;
    try {
      setUploadProgress(1);
      await adminApi.uploadEpisodeVideo(
        episode.id,
        file,
        episode.duration_seconds || 90,
        (pct) => setUploadProgress(pct),
      );
      setUploadProgress(null);
      onToast(`Video uploaded for Ep ${episode.episode_number}!`);
      await openDetail(detail.series.id);
      await onRefresh();
    } catch (err: any) {
      setUploadProgress(null);
      onToast(err.message || 'Video upload failed', true);
    }
  }

  async function handleUploadThumb(episodeId: string, file?: File) {
    if (!file || !detail) return;
    try {
      await adminApi.uploadEpisodeThumbnail(episodeId, file);
      onToast('Thumbnail uploaded.');
      await openDetail(detail.series.id);
    } catch (err: any) {
      onToast(err.message || 'Thumbnail upload failed', true);
    }
  }

  async function handlePreviewEpisode(episodeId: string) {
    try {
      const session = await adminApi.createPlaybackSession(episodeId);
      if (!session.hasVideoMedia || !session.streamUrl) {
        onToast('Upload an MP4/WebM or attach an HLS URL first.', true);
        return;
      }
      setPreviewUrl(session.streamUrl);
    } catch (err: any) {
      onToast(err.message || 'Unable to launch preview', true);
    }
  }

  if (selectedId && detail) {
    const { series, seasons, episodes } = detail;
    return (
      <div className="space-y-6">
        <button
          onClick={() => {
            setSelectedId(null);
            setDetail(null);
          }}
          className="inline-flex items-center gap-2 text-sm text-zinc-400 hover:text-gold"
        >
          <ArrowLeft className="h-4 w-4" />
          Back to All Dramas
        </button>

        {/* Series Header + Poster/Banner Upload */}
        <div className="rounded-xl border border-zinc-800 bg-charcoal p-6">
          <div className="flex flex-col gap-6 lg:flex-row">
            <div className="flex gap-4">
              <div className="space-y-2">
                <img
                  src={series.posterUrl}
                  alt={series.title}
                  className="h-44 w-32 rounded-lg border border-zinc-700 object-cover bg-obsidian"
                />
                <label className="flex cursor-pointer items-center justify-center gap-1 rounded-md border border-zinc-700 bg-obsidian px-2 py-1.5 text-xs text-zinc-200 hover:border-gold">
                  <ImagePlus className="h-3.5 w-3.5 text-gold" />
                  Poster
                  <input
                    type="file"
                    accept="image/png,image/jpeg,image/webp"
                    className="hidden"
                    onChange={(e) =>
                      handleUploadImage('poster', series.id, e.target.files?.[0])
                    }
                  />
                </label>
              </div>
              <div className="space-y-2">
                <img
                  src={series.bannerUrl}
                  alt={`${series.title} banner`}
                  className="h-44 w-64 rounded-lg border border-zinc-700 object-cover bg-obsidian"
                />
                <label className="flex cursor-pointer items-center justify-center gap-1 rounded-md border border-zinc-700 bg-obsidian px-2 py-1.5 text-xs text-zinc-200 hover:border-gold">
                  <ImagePlus className="h-3.5 w-3.5 text-gold" />
                  Banner (16:9)
                  <input
                    type="file"
                    accept="image/png,image/jpeg,image/webp"
                    className="hidden"
                    onChange={(e) =>
                      handleUploadImage('banner', series.id, e.target.files?.[0])
                    }
                  />
                </label>
              </div>
            </div>

            <div className="flex-1 space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div>
                  <span className="rounded-full bg-gold/15 px-2.5 py-0.5 text-xs font-semibold text-gold">
                    {series.genre_name} • {series.language.toUpperCase()}
                  </span>
                  <h2 className="mt-2 text-2xl font-bold text-white">{series.title}</h2>
                </div>
                <div className="flex flex-wrap items-center gap-2">
                  <button
                    onClick={() => openEditModal(series)}
                    className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-xs font-semibold text-zinc-200 hover:border-gold"
                  >
                    Edit Details
                  </button>
                  <button
                    onClick={() => handleTogglePublish(series)}
                    className={`rounded-lg px-4 py-2 text-xs font-semibold ${
                      series.publication_status === 'published'
                        ? 'border border-emerald-500/40 bg-emerald-500/15 text-emerald-300'
                        : 'bg-gold text-obsidian'
                    }`}
                  >
                    {series.publication_status === 'published'
                      ? 'Published (Click to Unpublish)'
                      : 'Publish Series'}
                  </button>
                  <button
                    onClick={() => setConfirmDeleteSeriesId(series.id)}
                    className="rounded-lg border border-red-500/40 bg-red-500/10 p-2 text-red-400 hover:bg-red-500/20"
                    title="Delete Series"
                  >
                    <Trash2 className="h-4 w-4" />
                  </button>
                </div>
              </div>
              <p className="text-sm text-zinc-300">{series.description}</p>
              <div className="flex flex-wrap gap-4 text-xs text-zinc-400">
                <span>Free episodes: {series.free_episode_count}</span>
                <span>Series pass: ₹{(series.series_price_paise / 100).toFixed(0)} / 24h</span>
                <span>Seasons: {seasons.length}</span>
                <span>Episodes: {episodes.length}</span>
              </div>
            </div>
          </div>
        </div>

        {/* Seasons Manager */}
        <div className="rounded-xl border border-zinc-800 bg-charcoal p-5 space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="text-sm font-semibold text-gold">
              Seasons ({seasons.length})
            </span>
            <form onSubmit={handleCreateSeason} className="flex flex-wrap gap-2">
              <input
                type="number"
                min={1}
                value={newSeasonNum}
                onChange={(e) => setNewSeasonNum(e.target.value)}
                className="w-20 rounded-lg border border-zinc-700 bg-obsidian px-2.5 py-1.5 text-xs text-white"
                placeholder="No."
              />
              <input
                value={newSeasonTitle}
                onChange={(e) => setNewSeasonTitle(e.target.value)}
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-1.5 text-xs text-white"
                placeholder="Season title (e.g. Season 2)"
              />
              <button
                type="submit"
                className="rounded-lg border border-gold/50 bg-gold/10 px-3 py-1.5 text-xs font-semibold text-gold hover:bg-gold/20"
              >
                + Add Season
              </button>
            </form>
          </div>
          <div className="flex flex-wrap gap-2">
            <button
              onClick={() => setSelectedSeasonId('all')}
              className={`rounded-full px-3 py-1 text-xs font-semibold ${
                selectedSeasonId === 'all'
                  ? 'bg-gold text-obsidian'
                  : 'border border-zinc-700 text-zinc-300'
              }`}
            >
              All Seasons
            </button>
            {seasons.map((sn) => (
              <button
                key={sn.id}
                onClick={() => setSelectedSeasonId(sn.id)}
                className={`rounded-full px-3 py-1 text-xs font-semibold ${
                  selectedSeasonId === sn.id
                    ? 'bg-gold text-obsidian'
                    : 'border border-zinc-700 text-zinc-300'
                }`}
              >
                S{sn.season_number}: {sn.title}
              </button>
            ))}
          </div>
        </div>

        {/* Add Episode Form */}
        <form
          onSubmit={handleCreateEpisode}
          className="rounded-xl border border-zinc-800 bg-charcoal p-5 space-y-4"
        >
          <div className="flex items-center gap-2 text-sm font-semibold text-gold">
            <Plus className="h-4 w-4" /> Add New Episode
          </div>
          <div className="grid grid-cols-1 gap-3 md:grid-cols-6">
            <input
              type="number"
              min={1}
              placeholder="Ep #"
              value={epNumber}
              onChange={(e) => setEpNumber(e.target.value)}
              className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            />
            <input
              required
              placeholder="Episode title (e.g. Midnight Witness)"
              value={epTitle}
              onChange={(e) => setEpTitle(e.target.value)}
              className="md:col-span-2 rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            />
            <select
              value={epTargetSeasonId}
              onChange={(e) => setEpTargetSeasonId(e.target.value)}
              className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            >
              {seasons.map((sn) => (
                <option key={sn.id} value={sn.id}>
                  {sn.title}
                </option>
              ))}
            </select>
            <select
              value={epAccessRule}
              onChange={(e) => setEpAccessRule(e.target.value as any)}
              className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            >
              <option value="free">Free</option>
              <option value="standard">Locked (Ad/₹2/Member)</option>
              <option value="premium_only">Membership Only</option>
            </select>
            <button
              type="submit"
              className="rounded-lg bg-gold px-4 py-2 text-sm font-semibold text-obsidian hover:bg-goldMuted"
            >
              Add Episode
            </button>
          </div>
          <div className="grid grid-cols-1 gap-3 md:grid-cols-5">
            <input
              placeholder="Short episode hook / synopsis..."
              value={epDesc}
              onChange={(e) => setEpDesc(e.target.value)}
              className="md:col-span-2 rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            />
            <input
              type="number"
              min={10}
              value={epDuration}
              onChange={(e) => setEpDuration(Number(e.target.value))}
              className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              placeholder="Seconds"
            />
            <input
              type="date"
              value={epReleaseDate}
              onChange={(e) => setEpReleaseDate(e.target.value)}
              className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              title="Schedule release date"
            />
            <select
              value={epPublishStatus}
              onChange={(e) => setEpPublishStatus(e.target.value as any)}
              className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            >
              <option value="published">Publish Immediately</option>
              <option value="scheduled">Scheduled Release</option>
              <option value="draft">Save as Draft</option>
            </select>
          </div>
        </form>

        {uploadProgress !== null && (
          <div className="rounded-xl border border-gold/40 bg-charcoal p-4">
            <div className="flex justify-between text-xs text-gold mb-2">
              <span>Uploading video stream file...</span>
              <span>{uploadProgress}%</span>
            </div>
            <div className="h-2 w-full rounded-full bg-obsidian overflow-hidden">
              <div
                className="h-full bg-gold transition-all"
                style={{ width: `${uploadProgress}%` }}
              />
            </div>
          </div>
        )}

        {/* Episodes Table */}
        <div className="rounded-xl border border-zinc-800 bg-charcoal overflow-hidden">
          <div className="border-b border-zinc-800 px-5 py-3 flex items-center justify-between">
            <span className="text-sm font-semibold text-white">
              Episodes ({episodes.length})
            </span>
            <span className="text-xs text-zinc-400">
              Upload MP4/WebM per episode or attach Cloudflare Stream / HLS manifest URL
            </span>
          </div>
          <div className="divide-y divide-zinc-800/80">
            {episodes
              .filter(
                (ep) =>
                  selectedSeasonId === 'all' || ep.season_id === selectedSeasonId,
              )
              .map((ep) => {
              const hasVideo = Boolean(ep.video_asset_ref || ep.hls_manifest_url);
              return (
                <div
                  key={ep.id}
                  className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between"
                >
                  <div className="flex items-center gap-3">
                    <img
                      src={ep.thumbnailUrl}
                      alt={ep.title}
                      className="h-14 w-24 rounded-md border border-zinc-700 object-cover bg-obsidian"
                    />
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-semibold text-white text-sm">
                          #{ep.episode_number} {ep.title}
                        </span>
                        <span
                          className={`rounded px-2 py-0.5 text-[10px] font-bold uppercase ${
                            ep.access_rule === 'free'
                              ? 'bg-emerald-500/20 text-emerald-300'
                              : ep.access_rule === 'premium_only'
                              ? 'bg-purple-500/20 text-purple-300'
                              : 'bg-amber-500/20 text-amber-300'
                          }`}
                        >
                          {ep.access_rule}
                        </span>
                        <span className="rounded bg-zinc-800 px-2 py-0.5 text-[10px] text-zinc-300">
                          {ep.publication_status}
                        </span>
                      </div>
                      <div className="mt-1 text-xs text-zinc-400">
                        {ep.duration_seconds}s •{' '}
                        {hasVideo ? (
                          <span className="text-emerald-400">
                            Video Ready ({ep.storage_provider || 'uploaded'})
                          </span>
                        ) : (
                          <span className="text-zinc-500">No video uploaded yet</span>
                        )}
                      </div>
                    </div>
                  </div>

                  <div className="flex flex-wrap items-center gap-2">
                    <label className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-gold/50 bg-gold/10 px-2.5 py-1.5 text-xs font-medium text-gold hover:bg-gold/20">
                      <Upload className="h-3.5 w-3.5" />
                      Upload MP4
                      <input
                        type="file"
                        accept="video/mp4,video/webm,video/quicktime"
                        className="hidden"
                        onChange={(e) => handleUploadVideo(ep, e.target.files?.[0])}
                      />
                    </label>
                    <button
                      onClick={() => {
                        setHlsTargetEpId(ep.id);
                        setHlsUrlInput(ep.hls_manifest_url || '');
                      }}
                      className="rounded-md border border-zinc-700 px-2.5 py-1.5 text-xs text-zinc-300 hover:border-gold"
                    >
                      HLS URL
                    </button>
                    <label className="inline-flex cursor-pointer items-center gap-1 rounded-md border border-zinc-700 px-2.5 py-1.5 text-xs text-zinc-300 hover:border-gold">
                      Thumb
                      <input
                        type="file"
                        accept="image/png,image/jpeg,image/webp"
                        className="hidden"
                        onChange={(e) => handleUploadThumb(ep.id, e.target.files?.[0])}
                      />
                    </label>
                    {hasVideo && (
                      <button
                        onClick={() => handlePreviewEpisode(ep.id)}
                        className="inline-flex items-center gap-1 rounded-md bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white hover:bg-emerald-500"
                      >
                        <Play className="h-3 w-3" /> Preview
                      </button>
                    )}
                    <button
                      onClick={async () => {
                        const next =
                          ep.publication_status === 'published' ? 'draft' : 'published';
                        await adminApi.updateEpisode(ep.id, {
                          publicationStatus: next,
                        });
                        await openDetail(series.id);
                      }}
                      className="rounded-md border border-zinc-700 px-2.5 py-1.5 text-xs text-zinc-300 hover:border-gold"
                    >
                      {ep.publication_status === 'published' ? 'Unpublish' : 'Publish'}
                    </button>
                    <button
                      onClick={async () => {
                        if (!window.confirm(`Delete Episode #${ep.episode_number}?`)) return;
                        await adminApi.deleteEpisode(ep.id);
                        onToast('Episode deleted.');
                        await openDetail(series.id);
                        await onRefresh();
                      }}
                      className="rounded-md border border-red-500/30 p-1.5 text-red-400 hover:bg-red-500/15"
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        {/* HLS External URL Modal */}
        {hlsTargetEpId && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4">
            <div className="w-full max-w-md rounded-xl border border-zinc-700 bg-charcoal p-6 space-y-4">
              <h3 className="text-lg font-bold text-white">Attach External HLS / CDN Video URL</h3>
              <input
                type="url"
                value={hlsUrlInput}
                onChange={(e) => setHlsUrlInput(e.target.value)}
                placeholder="https://customer-...cloudflarestream.com/.../manifest/video.m3u8"
                className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
              <div className="flex justify-end gap-2">
                <button
                  onClick={() => setHlsTargetEpId(null)}
                  className="rounded-lg border border-zinc-700 px-4 py-2 text-xs text-zinc-300"
                >
                  Cancel
                </button>
                <button
                  onClick={async () => {
                    try {
                      await adminApi.attachExternalVideo(hlsTargetEpId, hlsUrlInput, 95);
                      setHlsTargetEpId(null);
                      onToast('External HLS video linked.');
                      await openDetail(series.id);
                    } catch (err: any) {
                      onToast(err.message || 'Failed to link HLS URL', true);
                    }
                  }}
                  className="rounded-lg bg-gold px-4 py-2 text-xs font-semibold text-obsidian"
                >
                  Save Stream URL
                </button>
              </div>
            </div>
          </div>
        )}

        {/* Edit Drama Details Modal */}
        {showEditModal && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4">
            <form
              onSubmit={handleSaveDramaEdits}
              className="w-full max-w-lg rounded-2xl border border-zinc-700 bg-charcoal p-6 space-y-4"
            >
              <div className="flex items-center justify-between">
                <h3 className="text-lg font-bold text-white">Edit Drama Details</h3>
                <button
                  type="button"
                  onClick={() => setShowEditModal(false)}
                  className="text-zinc-400 hover:text-white"
                >
                  <X className="h-5 w-5" />
                </button>
              </div>
              <input
                required
                value={editTitle}
                onChange={(e) => setEditTitle(e.target.value)}
                placeholder="Series Title"
                className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
              <textarea
                required
                rows={3}
                value={editDesc}
                onChange={(e) => setEditDesc(e.target.value)}
                placeholder="Synopsis"
                className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
              <div className="grid grid-cols-2 gap-3">
                <input
                  type="number"
                  min={0}
                  value={editFreeEps}
                  onChange={(e) => setEditFreeEps(Number(e.target.value))}
                  placeholder="Free Episodes"
                  className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
                />
                <input
                  type="number"
                  min={0}
                  value={editPriceInr}
                  onChange={(e) => setEditPriceInr(Number(e.target.value))}
                  placeholder="24h Pass INR"
                  className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
                />
              </div>
              <div className="flex gap-4 text-xs text-zinc-200">
                <label className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={editFeatured}
                    onChange={(e) => setEditFeatured(e.target.checked)}
                  />
                  Featured Banner
                </label>
                <label className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={editTrending}
                    onChange={(e) => setEditTrending(e.target.checked)}
                  />
                  Trending Rank
                </label>
              </div>
              <div className="flex justify-end gap-2">
                <button
                  type="button"
                  onClick={() => setShowEditModal(false)}
                  className="rounded-lg border border-zinc-700 px-4 py-2 text-xs text-zinc-300"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="rounded-lg bg-gold px-4 py-2 text-xs font-semibold text-obsidian"
                >
                  Save Changes
                </button>
              </div>
            </form>
          </div>
        )}

        {/* Inline Video Preview Modal */}
        {previewUrl && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/85 p-4">
            <div className="w-full max-w-lg rounded-2xl border border-zinc-700 bg-charcoal p-4 space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-sm font-semibold text-gold">
                  Protected Stream Preview (Signed Token)
                </span>
                <button
                  onClick={() => setPreviewUrl(null)}
                  className="rounded-lg p-1 text-zinc-400 hover:text-white"
                >
                  <X className="h-5 w-5" />
                </button>
              </div>
              <video
                src={previewUrl}
                controls
                autoPlay
                className="max-h-[70vh] w-full rounded-xl bg-black"
              />
            </div>
          </div>
        )}
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h2 className="text-lg font-bold text-white">Drama Catalog & Uploads</h2>
          <p className="text-xs text-zinc-400">
            Create series, upload vertical posters, organize seasons & episodes, and upload video files.
          </p>
        </div>
        <button
          onClick={() => setShowCreateModal(true)}
          className="inline-flex items-center gap-2 rounded-lg bg-gold px-4 py-2.5 text-sm font-semibold text-obsidian hover:bg-goldMuted"
        >
          <Plus className="h-4 w-4" /> Create New Drama
        </button>
      </div>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        {seriesList.map((s) => (
          <div
            key={s.id}
            className="flex gap-4 rounded-xl border border-zinc-800 bg-charcoal p-4 hover:border-gold/50 transition"
          >
            <img
              src={s.posterUrl}
              alt={s.title}
              className="h-36 w-24 shrink-0 rounded-lg border border-zinc-700 object-cover bg-obsidian"
            />
            <div className="flex flex-1 flex-col justify-between min-w-0">
              <div>
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11px] font-semibold uppercase tracking-wider text-gold">
                    {s.genre_name} • {s.language.toUpperCase()}
                  </span>
                  <span
                    className={`rounded px-2 py-0.5 text-[10px] font-bold uppercase ${
                      s.publication_status === 'published'
                        ? 'bg-emerald-500/20 text-emerald-300'
                        : 'bg-zinc-700 text-zinc-300'
                    }`}
                  >
                    {s.publication_status}
                  </span>
                </div>
                <h3 className="mt-1 truncate text-base font-bold text-white">{s.title}</h3>
                <p className="mt-1 line-clamp-2 text-xs text-zinc-400">{s.description}</p>
              </div>
              <div className="mt-3 flex items-center justify-between pt-2 border-t border-zinc-800">
                <span className="text-xs text-zinc-400">
                  {s.total_episodes} eps • {s.uploaded_video_count || 0} videos
                </span>
                <div className="flex gap-2">
                  <button
                    onClick={() => openDetail(s.id)}
                    className="inline-flex items-center gap-1 rounded-md bg-zinc-800 px-3 py-1.5 text-xs font-medium text-white hover:bg-gold hover:text-obsidian"
                  >
                    <Layers className="h-3.5 w-3.5" /> Manage
                  </button>
                  <button
                    onClick={() => setConfirmDeleteSeriesId(s.id)}
                    className="rounded-md border border-red-500/30 p-1.5 text-red-400 hover:bg-red-500/15"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                </div>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Create Drama Modal */}
      {showCreateModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4">
          <form
            onSubmit={handleCreateDrama}
            className="w-full max-w-xl rounded-2xl border border-zinc-700 bg-charcoal p-6 space-y-4 max-h-[90vh] overflow-y-auto"
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2 text-lg font-bold text-white">
                <Film className="h-5 w-5 text-gold" /> Create Original Short Drama
              </div>
              <button
                type="button"
                onClick={() => setShowCreateModal(false)}
                className="text-zinc-400 hover:text-white"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <input
                required
                placeholder="English Title *"
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white sm:col-span-2"
              />
              <input
                placeholder="Telugu Title (optional)"
                value={titleTe}
                onChange={(e) => setTitleTe(e.target.value)}
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
              <input
                placeholder="Hindi Title (optional)"
                value={titleHi}
                onChange={(e) => setTitleHi(e.target.value)}
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
              <select
                value={genreId}
                onChange={(e) => setGenreId(e.target.value)}
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              >
                {genres.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.name_en}
                  </option>
                ))}
              </select>
              <select
                value={language}
                onChange={(e) => setLanguage(e.target.value as any)}
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              >
                <option value="te">Telugu (TE)</option>
                <option value="hi">Hindi (HI)</option>
                <option value="en">English (EN)</option>
              </select>
              <input
                type="number"
                min={0}
                value={freeEpisodes}
                onChange={(e) => setFreeEpisodes(Number(e.target.value))}
                placeholder="Free Episodes (default 6)"
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
              <input
                type="number"
                min={0}
                value={seriesPriceInr}
                onChange={(e) => setSeriesPriceInr(Number(e.target.value))}
                placeholder="24h Series Pass ₹ (default 2)"
                className="rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
              />
            </div>
            <textarea
              required
              rows={3}
              placeholder="Drama synopsis / logline *"
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            />
            <input
              placeholder="Cast (comma separated e.g. Kavya Reddy:Lead, Arjun Verma:Lead)"
              value={castLine}
              onChange={(e) => setCastLine(e.target.value)}
              className="w-full rounded-lg border border-zinc-700 bg-obsidian px-3 py-2 text-sm text-white"
            />
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setShowCreateModal(false)}
                className="rounded-lg border border-zinc-700 px-4 py-2 text-xs text-zinc-300"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="inline-flex items-center gap-1 rounded-lg bg-gold px-5 py-2 text-xs font-semibold text-obsidian"
              >
                <Check className="h-4 w-4" /> Create Drama & Add Episodes
              </button>
            </div>
          </form>
        </div>
      )}

      {/* Safe Delete Confirmation Modal */}
      {confirmDeleteSeriesId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4">
          <div className="w-full max-w-md rounded-xl border border-red-500/40 bg-charcoal p-6 space-y-4">
            <h3 className="text-lg font-bold text-white">Confirm Drama Removal</h3>
            <p className="text-sm text-zinc-300">
              Dramas without purchase history will be permanently deleted along with their episodes and uploaded files. Dramas with verified transactions are archived safely to preserve financial audit records.
            </p>
            <div className="flex justify-end gap-2">
              <button
                onClick={() => setConfirmDeleteSeriesId(null)}
                className="rounded-lg border border-zinc-700 px-4 py-2 text-xs text-zinc-300"
              >
                Cancel
              </button>
              <button
                onClick={() => handleDeleteSeries(confirmDeleteSeriesId)}
                className="rounded-lg bg-red-600 px-4 py-2 text-xs font-semibold text-white hover:bg-red-500"
              >
                Confirm Delete
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
