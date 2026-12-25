# ADR P1-02 — Portfolio Short Video Pipeline & Cost Estimate

- **Status:** Proposed (flag `PORTFOLIO_VIDEO = OFF` until FR-B14 sign-off)
- **Requirements:** FR-B09, FR-B14, NFR-10 · **AT:** AT-07 (video part)

## 1. Enforced Technical Limits
Enforced server-side by `command.p1_validate_portfolio_video` and client-side by `validatePortfolioVideo`:
- Maximum duration: **30 seconds** (`1..30`)
- Maximum encoded file size: **25 MiB** (`26,214,400` bytes)
- Allowed MIME types: `video/mp4`, `video/webm`
- Mandatory poster frame: existing `media_assets` row (`poster_media_id`)
- Playback rule: **no autoplay on cellular connections**

## 2. Transcoding Choice
- **Recommended default:** on-device client pre-compression (720p H.264/MP4, ≤ 4 Mbps, metadata/EXIF stripped) before signed upload to `private-media`. Avoids GPU transcoding worker spend during early scale.
- **Fallback (future):** managed transcoding queue only if upload failure rate or codec incompatibility exceeds pilot threshold.

## 3. Cost Estimate Model (before enabling flag)
Assumptions per 1,000 active brands uploading 2 videos/month (avg 12 MiB each):
- **Storage added/month:** ~24 GB/month (~288 GB/year before lifecycle archival)
- **Egress estimate:** assuming 200 views/brand/month at 12 MiB avg = ~480 GB/month egress (reduced sharply by disabling cellular autoplay and rendering poster frames first)
- **Moderation/safety cost:** manual moderation review queue SLA increases proportionally with video count; automated safety scanning vendor requires PDPL review before activation.

## 4. Enablement Gate
Do not enable `PORTFOLIO_VIDEO` in staging/production until Owner approves the storage/egress budget ceiling and moderation capacity (FR-B14).
