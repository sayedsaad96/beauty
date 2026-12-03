# Beauty Services Marketplace — Documentation Index

V1 = one Flutter **Android** app (Client/Guest, Makeup Artist, Beauty Center, Model) with Service Bookings + Beauty Collaborations, **Supabase-only** backend, and a separate internal **Admin web panel** for the Platform Owner and authorized staff. Commerce is out of V1.

## Authority order (on conflict)

1. Errata: PRD §36 (v1.4.1) and Design §42 (v1.6.1)
2. **PRD v1.4** — scope, FRs, canonical enums, AT IDs (functional authority)
3. **Design v1.6** — Supabase architecture, data model, command contracts
4. `architecture/` — ADR-16+, data dictionary, state machines, security model (implementation detail completing 2–3)
5. Figma prototype — visual identity and UX patterns only (behaviour defers to 1–4)

## Product & design sources

| Document | Purpose |
|---|---|
| `Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md` | Product requirements, FR→AT matrix (§18), open decisions (§22) |
| `Beauty_Services_Marketplace_Design_v1.6_CANONICAL_ADMIN.md` | System design, Supabase runtime, command registry (§13), admin contract (§39) |
| `Beauty_Commerce_Post_V1_Roadmap.md` | Future Commerce only (not V1) |

## Audit

| Document | Purpose |
|---|---|
| `audit/documentation-audit.md` | 42 findings (contradictions, gaps, DB/architecture/security issues, repo blockers) and their resolutions |
| `audit/open-decisions-and-blockers.md` | Owner/legal/commercial decisions (OD-01…OD-21), what each blocks, and the safe default until decided |

## Architecture

| Document | Purpose |
|---|---|
| `architecture/architecture-decisions.md` | ADR-16…ADR-34 (repo layout, command path, admin stack/auth, Flutter architecture, attribution, time, testing, envs, flags) |
| `architecture/system-architecture.md` | Runtime diagram, Edge Functions and commands, SQL conventions, Flutter/Admin module map, environments, CI/CD, backups |
| `architecture/data-dictionary.md` | Canonical tables, columns, constraints, enums (PRD canonical + proposed), config defaults |
| `architecture/state-machines.md` | Every status transition: command, actor, guards, capacity effect; origin/relationship derivation |
| `architecture/security-model.md` | Principals, permission matrix, RLS matrix, storage buckets, rate limits, PII rules, threat model |

## Design (Figma review)

| Document | Purpose |
|---|---|
| `design/ui-ux-gap-analysis.md` | Critical gaps, enum alignment, P1 leaks, 41 missing screens/states (NS-01…NS-41), UX improvements |
| `design/design-system.md` | Binding Flutter/Admin tokens and component inventory (with accessibility fixes) |
| `design/screen-map.md` | Figma screen → route → task, with keep/adapt/exclude treatment |
| `design/figma-screens/*.md` | Detailed per-area inventories with file:line evidence |
| `design/figma-make-source/` | Read-only copy of the Figma Make prototype source (not built, not shipped) |

## Implementation plan

| Document | Purpose |
|---|---|
| `implementation/README.md` | Agent protocol, global Definition of Done, conventions |
| `implementation/milestones-and-release-gates.md` | M0–M11 exit criteria; gates G0–G5 mapped to PRD §21 |
| `implementation/execution-order.md` | Dependency-ordered list of all 157 tasks, lanes, critical path |
| `implementation/traceability-matrix.md` | All 141 FRs → tasks → ATs; all 63 ATs → tasks |
| `implementation/risk-register.md` | Technical/delivery risks |
| `implementation/progress.md` | Task status (single source) |
| `implementation/tasks/M00…M11*.md` | Task specifications |

**Start here:** `implementation/README.md`, then task `M0-01` in `implementation/tasks/M00-foundation.md`.
