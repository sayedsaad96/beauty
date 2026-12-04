# Implementation Plan — How to Use It

This folder is the executable plan for V1 (Flutter Android + Supabase + internal Admin web). It is written so that **one AI coding agent executes one task at a time**, verifies it, records the result, and the next agent continues without guessing.

## Files

| File | Purpose |
|---|---|
| `milestones-and-release-gates.md` | Milestones M0–M11, exit criteria, release gates G1–G5 |
| `execution-order.md` | Dependency-ordered task list and parallel lanes |
| `traceability-matrix.md` | Every FR → tasks → AT; every AT → test location |
| `risk-register.md` | Technical/delivery risks with mitigations and owners |
| `progress.md` | Status of every task (the only place status is recorded) |
| `tasks/M00-foundation.md` … `tasks/M11-p1-backlog.md` | Task specifications |

## Sources of truth an agent must read before a task

1. The task itself (and only the sections of the docs it cites).
2. `docs/architecture/data-dictionary.md` (names, enums), `state-machines.md` (transitions), `security-model.md` (RLS, permissions), `system-architecture.md` (where code goes), `architecture-decisions.md` (ADR-16+).
3. `docs/design/design-system.md` and the task's **UI reference** (Figma screen IDs → `docs/design/figma-screens/*.md` and the prototype source in `docs/design/figma-make-source/`).
4. PRD v1.4 for functional rules and Design v1.6 for architecture. On conflict, PRD wins for behaviour and Design for architecture. The errata (§36 PRD / §42 Design) override both.
5. ADR-29 defines hosted Supabase development. When a task describes a local stack, run the equivalent check on the isolated hosted test target. Run migration replay and any fixture resets only on a disposable test target.

## Agent protocol (every task)

1. **Check readiness.** In `progress.md`, each dependency must be `DONE`, or `GATED` with the documented local/synthetic interface already verified for the dependent work. Record any such dependency; do not treat it as release evidence or use it for real-provider or real-domain operation. Otherwise stop and pick another `READY` task.
2. **Mark `IN_PROGRESS`** in `progress.md` with the date.
3. **Stay in scope.** Touch only the files the task lists (plus generated files such as `pubspec.lock`, `*.g.dart`, `supabase/types`). If you need something outside the scope, stop and add a note to the task's row in `progress.md` instead of improvising.
4. **Never decide open items.** If a step depends on an `OD-xx` in `docs/audit/open-decisions-and-blockers.md`, implement the documented safe default while open. Once approval is recorded, complete the explicitly specified integration and verification work before enabling real use; never infer approval from code completion.
5. **Implement, then verify** using the task's *Tests* and *Acceptance criteria*. Run the task's verification commands and paste the summary (pass counts) into the `progress.md` notes.
6. **Global Definition of Done** (below) must hold.
7. **Commit** with message `<task-id>: <title>` (one task per commit or PR). Record `DONE` after the task's criteria pass, or `GATED` with tested local scope and outstanding external evidence.
8. If blocked, mark `BLOCKED` with the reason and the exact error.

## Global Definition of Done (applies to every task)

- [ ] All task acceptance criteria demonstrably met; listed tests written and passing locally.
- [ ] Tests that evidence an AT are named with the AT id (ADR-28), e.g. `AT-12 first confirm wins`.
- [ ] `tool/ci/verify` passes (format, analyze/lint, unit tests) — from M0-12 onward.
- [ ] Backend tasks replay the migrations on a clean hosted test target and pass pgTAP. New tables have RLS policies with allow **and** deny tests and use the grants specified in `security-model.md`.
- [ ] Edge tasks: request/response schemas added under `/contracts`; error codes from ADR-33 only; idempotent replay test present for mutating commands.
- [ ] Flutter UI tasks: uses design-system components only; all strings in `app_ar.arb`; RTL verified; loading/empty/error/offline/permission-denied states handled; widget tests for each state; golden test for the primary state; semantics labels on interactive elements; 48dp touch targets.
- [ ] Admin UI tasks: page-level loading/empty/error/permission-denied; destructive actions need reason + confirmation; Vitest + Playwright test for the main path.
- [ ] No secrets, no `service_role`, no PII in logs; no Commerce surfaces (FR-SC01).
- [ ] No canonical enum or table name changed; no open decision silently resolved.
- [ ] `progress.md` updated.

## Conventions

- **Migrations:** `supabase migration new <task_id>_<slug>` (e.g. `m3_06_booking_request`). Never edit an applied migration.
- **pgTAP:** `supabase/tests/database/<domain>/<task_id>_<slug>.test.sql`.
- **Race tests:** `supabase/tests/concurrency/<slug>.test.ts` (Deno, parallel connections to the local DB).
- **Edge:** `supabase/functions/<function>/handlers/<command>.ts`; the **first task that adds a command to a function creates the function folder** from the `_shared` template (M1-04). Tests: `supabase/functions/<function>/tests/<command>.test.ts`.
- **Contracts:** `contracts/commands/<command>.request.json` / `.response.json`; fixtures `contracts/fixtures/<command>/*.json`.
- **Flutter:** `lib/features/<feature>/...`; tests mirror paths under `test/`; E2E under `integration_test/<role>/<flow>_test.dart`.
- **Admin:** `admin/src/features/<feature>/...`; tests `*.test.tsx`; E2E `admin/e2e/<flow>.spec.ts`.
- **Seed data:** synthetic only, deterministic UUIDs, in `supabase/seed.sql` and `supabase/seed/` fragments; never real names/phones.
- **Verification commands** (available after M0): `tool/ci/verify`, `tool/ci/backend`, `tool/ci/e2e`. On Windows use the `.ps1` variants.

## Task specification format

```
### Mx-yy — Title
- Depends on: …        - Requirements: FR-… · AT-…        - UI reference: Figma screen IDs / NS-xx / —
- Files: create/modify paths
- Steps: numbered, concrete
- Acceptance criteria: observable outcomes
- Tests: what to write and where
- DoD (task-specific): additions to the global DoD
```

## Task status values (`progress.md`)

`TODO` (dependencies not done) · `READY` · `IN_PROGRESS` · `BLOCKED` · `DONE` · `GATED` (code done but enabling depends on an open decision). Local development completion may be DONE where a task explicitly separates later deployment evidence; a gate cannot pass until its required integration and staging results are recorded.
