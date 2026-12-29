# ReelGatha Video Hosting, Storage & Streaming Limits

There is **no unlimited free video hosting or CDN bandwidth** on public cloud platforms. ReelGatha separates video metadata in PostgreSQL/SQLite (`video_assets`) from binary video object storage so the platform can launch on free tiers and upgrade storage seamlessly without schema rewrites.

## 1. Supported Storage & Streaming Paths

| Mode (`STORAGE_MODE`) | Binary Storage Location | Streaming Delivery | Free-Tier Limits & Caveats |
| --- | --- | --- | --- |
| `local_fs` (Default) | Backend server disk (`backend/storage/videos/`) | Protected Express HTTP `206 Partial Content` byte-range streaming via HMAC-signed short-lived tokens | Bounded by host disk size. Ephemeral on stateless free PaaS containers unless persistent disk or external object storage is configured. |
| `supabase_storage` | Supabase Storage bucket (`episode-videos`) | Authenticated/signed server redirect or proxy | **Supabase Free:** `500 MB` database, `1 GB` total file storage, **`50 MB` max single file upload**, `5 GB` uncached + `5 GB` cached egress/month. Projects pause after 7 days of inactivity. |
| `cloudflare_r2` (Recommended Free Object Storage) | Cloudflare R2 bucket | Zero-egress public/CDN delivery or presigned URL | **Cloudflare R2 Free:** `10 GB-month` storage, `1M` Class A ops/mo, `10M` Class B ops/mo, **\$0 egress fees**. Requires adding `@aws-sdk/client-s3` adapter & S3 API keys when activating `STORAGE_MODE=cloudflare_r2`. |
| `external_hls` (Admin URL Attach) | Cloudflare Stream / Bunny Stream / self-hosted HLS CDN | Adaptive Bitrate HLS (`.m3u8`) returned by `/api/v1/episodes/:id/playback-session` | Admin attaches pre-transcoded HLS manifest URL in the Admin Console. Paid CDN usage applies per provider pricing. |

## 2. Transcoding & `ffmpeg` Capability Check

- `ffmpeg` and `ffprobe` are **not preinstalled** in this development environment (`health.ffmpegAvailable === false`).
- Therefore, uploaded MP4/WebM/MOV files are served natively using HTTP `206 Partial Content` byte-range requests (allowing fast portrait seek and progressive buffering on Android ExoPlayer and web HTML5 `<video>`).
- For adaptive multi-bitrate HLS (360p/720p/1080p) at scale:
  1. Upload short 9:16 episodes pre-encoded in H.264/AAC MP4 (typically `8–25 MB` per 90s vertical episode), **OR**
  2. Transcode locally with FFmpeg (`ffmpeg -i input.mp4 -hls_time 4 -hls_playlist_type vod master.m3u8`) before hosting segments on R2/CDN, **OR**
  3. Enable Cloudflare Stream / Bunny Stream when production revenue supports metered video minutes.

## 3. Security Guarantee

- Direct public static access to `/api/v1/media/files/videos/*` is **explicitly blocked (`403 DIRECT_VIDEO_ACCESS_FORBIDDEN`)**.
- Every video play request must pass `POST /api/v1/episodes/:episodeId/playback-session`, which evaluates server-side entitlement priority (`Free 1-6 -> Active Membership -> Active 24h Pass -> Wallet/Ad Unlock`) before minting a 10-minute HMAC-SHA256 stream token.
