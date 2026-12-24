# Performance & Load Report (M10-04)

Requirements: **NFR-05**, **NFR-11** (proposed target: **95% of common calls < 1,000 ms** on staging volume; **0** production data used).

## Synthetic Volume Profile (`tool/load/seed_volume.ts`)
- Brands: **300** (all `is_test = true`, deterministic UUIDs)
- Services: **2,000**
- Bookings: **50,000**
- Models: **500**

## Recorded Baselines & Staging Capture Table

| Scenario | Target p95 | Local baseline | Staging p50 | Staging p95 | Staging p99 | Status |
|---|---:|---:|---:|---:|---:|---|
| `search_catalog` | < 1,000 ms | GIN index verified in `M2-11` | _pending staging_ | _pending staging_ | _pending staging_ | GATED |
| `booking.preview` | < 1,000 ms | **49.89 ms p95** (20 calls, `M3-03` local seed) | _pending staging_ | _pending staging_ | _pending staging_ | GATED |
| `booking.request` | < 1,000 ms | Race suites passed (5×200 trials, `M3-10`) | _pending staging_ | _pending staging_ | _pending staging_ | GATED |
| `booking.confirm` | < 1,000 ms | Race suites passed (`M3-10`, `M6-10` 600 trials) | _pending staging_ | _pending staging_ | _pending staging_ | GATED |
| `directory.search` | < 1,000 ms | Pagination capped at 200 (`M6-04`/`M7-02`) | _pending staging_ | _pending staging_ | _pending staging_ | GATED |

## Key Indexes Verified in Migrations
- Arabic discovery GIN index (`search_documents`, `M2-11`)
- `service_bookings(brand_id, branch_id, scheduled_start_at)` and `service_bookings(client_user_id)` (`M3-01`)
- `booking_items(booking_id)` and `booking_events(booking_id, created_at)` (`M3-01`)
- `audit_events(created_at desc, id desc)` (`M9-12`)
- `outbox_events(lease_expires_at, id) where status='PROCESSING'` (`M3-11`)
- `rate_limit_buckets(window_end)` and `command_idempotency(created_at) where response is not null` (`M3-11`)

## Harness Verification
- Local dry run: `deno run --allow-read tool/load/scenarios.ts --dry-run` (also runnable via Node v24 TS-stripping shim).
- Live staging run (requires `STAGING_SUPABASE_URL` & `STAGING_SUPABASE_PUBLISHABLE_KEY`, refuses production-like hosts):
  `deno run --allow-env --allow-net tool/load/scenarios.ts`
- Follow-up: run Supabase performance advisors on staging after seeding 50k synthetic bookings and log any index regressions as separate tasks.
