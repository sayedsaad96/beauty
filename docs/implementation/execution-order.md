# Execution Order

The list below is a valid topological order of all 157 tasks (verified: no missing dependency references, no cycles). Use the readiness rule in `README.md` for `DONE` dependencies and verified local interfaces of `GATED` tasks. External gate evidence remains due at the named checkpoint. Agents working in parallel should pick the lowest-numbered `READY` task in their lane.

## Parallel lanes

| Lane | Typical tasks | Can run in parallel with |
|---|---|---|
| **DB/Edge** (SQL migrations, commands, race tests, jobs) | M0-06…M0-09, M1-01…M1-07, M1-12, M1-15, M2-01…M2-11, M2-20, M3-*, M4-07, M6-01…M6-16, M8-01, M8-03/04/07/09 backend parts | Android lane once a screen's backend is `DONE` |
| **Android** (Flutter UI and client logic) | M0-05, M0-11, M1-08…M1-11, M2-12…M2-19, M4-01…M4-06, M4-08…M4-11, M5-*, M7-*, M8-02, M8-05, M8-06, M8-08 | DB/Edge lane, Admin lane |
| **Admin** (React SPA) | M0-10, M1-13, M1-14 (UI), M9-* | other lanes; each admin page needs its `admin.*` command first |
| **Quality/Release** | M0-12, M0-13, M3-10, M10-* | continuous; M10 gates at the end |

Critical handoffs: M3-04 supplies the resource allocator used by M6-10; the booking-only G2 checkpoint runs at the end of M3, and the shared-resource race closes G2 after M6-10. M6-07 supplies the agreement schema for invitations in M6-06 and offers in M6-08. M10-12 and the provider handoffs supply executed staging evidence for G4.

## Ordered list

| # | Task | Title | Depends on |
|---|---|---|---|
| 1 | M0-01 | Initialize git repository and conventions | — |
| 2 | M0-02 | Pin the toolchain and verify the Dart SDK constraint | M0-01 |
| 3 | M0-03 | Local developer toolchain check script | M0-01 |
| 4 | M0-04 | Remove unused platform folders | M0-02 |
| 5 | M0-05 | Flutter app skeleton, flavors and lint baseline | M0-04 |
| 6 | M0-06 | Connect the hosted Supabase project | M0-03, M0-05 |
| 7 | M0-07 | Baseline database migration | M0-06 |
| 8 | M0-08 | Edge Functions shared library skeleton | M0-06 |
| 9 | M0-09 | Contracts package | M0-08 |
| 10 | M0-10 | Admin SPA skeleton | M0-01 |
| 11 | M0-11 | Flutter design tokens, theme, fonts and localization setup | M0-05, M0-09 |
| 12 | M0-12 | CI pipeline scripts and reference workflow | M0-05, M0-07, M0-08, M0-09, M0-10, M0-11 |
| 13 | M0-13 | AT coverage reporter | M0-12 |
| 14 | M1-01 | Reference data, legal documents, app config, feature flags | M0-07 |
| 15 | M1-02 | Profiles and identity tables | M1-01 |
| 16 | M1-03 | Command framework in SQL | M0-07 |
| 17 | M1-04 | Edge command gateway | M0-08, M0-09, M1-03 |
| 18 | M1-05 | Admin staff tables and admin authorization helpers | M1-03 |
| 19 | M1-06 | Phone OTP via Send-SMS hook with abuse controls | M1-04 |
| 20 | M1-07 | `account-command` | M1-02, M1-04 |
| 21 | M1-08 | Flutter core | M0-05, M0-09, M0-11 |
| 22 | M1-09 | Flutter design-system components | M0-11 |
| 23 | M1-10 | Flutter authentication & onboarding entry | M1-07, M1-08, M1-09 |
| 24 | M1-11 | Router, role-aware shells and role switcher | M1-10 |
| 25 | M1-12 | Feature flags and config consumption | M1-01, M1-04, M1-08 |
| 26 | M1-13 | Admin authentication (TOTP, aal2) | M0-10, M1-05 |
| 27 | M1-14 | `ops-command` gateway and staff management | M1-04, M1-05, M1-13 |
| 28 | M1-15 | Safety core tables | M1-02, M1-03 |
| 29 | M2-01 | Brand core tables and helpers | M1-02, M1-03 |
| 30 | M2-02 | Branches, hours, coverage, services, policies, branch services | M2-01 |
| 31 | M2-03 | Resources, capacity rules, reservation table | M2-02 |
| 32 | M2-04 | Media, portfolio tables, storage buckets | M2-02 |
| 33 | M2-09 | Entitlement core | M2-01 |
| 34 | M2-05 | `brand-command`: create, update, publish, pause | M2-01, M2-02, M1-04, M2-09 |
| 35 | M2-06 | `brand-command`: catalog, resources, policies, time blocks | M2-03, M2-05, M2-09 |
| 36 | M2-07 | `brand-command`: team | M2-05, M2-09 |
| 37 | M2-08 | Media pipeline and portfolio commands | M2-04, M2-09, M1-04 |
| 38 | M2-10 | Share links and attribution tokens | M2-05, M2-08, M1-04 |
| 39 | M2-11 | Arabic search and discovery filters | M2-02, M2-04 |
| 40 | M2-12 | Flutter: brand onboarding wizard | M1-11, M2-05, M2-06, M2-08 |
| 41 | M2-13 | Flutter: brand settings & share link | M2-12, M2-10 |
| 42 | M2-14 | Flutter: branches | M2-12 |
| 43 | M2-15 | Flutter: services catalog | M2-14 |
| 44 | M2-16 | Flutter: resources & time blocks | M2-14 |
| 45 | M2-17 | Flutter: team & permissions | M2-07, M2-12 |
| 46 | M2-18 | Flutter: brand portfolio management | M2-08, M2-15 |
| 47 | M2-19 | Flutter: plan & grant status | M2-09, M2-12 |
| 48 | M2-20 | CMS tables and public home content | M2-04 |
| 49 | M3-01 | Booking tables | M2-03, M2-09 |
| 50 | M3-02 | CRM tables | M3-01 |
| 51 | M3-03 | Availability preview | M3-01 |
| 52 | M3-04 | Reservation core | M3-01 |
| 53 | M3-05 | `booking.request` | M3-02, M3-03, M3-04, M2-10 |
| 54 | M3-06 | `booking.confirm` / `reject` / expiry | M3-05 |
| 55 | M3-07 | Deposit and refund events | M3-06 |
| 56 | M3-08 | Cancel and atomic reschedule | M3-06 |
| 57 | M3-09 | Completion, ack, no-show, disputes, review eligibility | M3-06 |
| 58 | M3-10 | Concurrency race suite (bookings) | M3-04…M3-09 |
| 59 | M3-11 | Jobs: cron, outbox dispatch, sweeps | M1-03, M1-04, M3-06, M3-09 |
| 60 | M4-01 | Home | M1-11, M2-11, M2-20, M3-01 |
| 61 | M4-02 | Explore and search | M4-01 |
| 62 | M4-03 | Look detail | M4-01, M2-18, M2-10 |
| 63 | M4-04 | Brand profile | M4-01, M2-10 |
| 64 | M4-05 | Booking wizard + guest OTP gate | M4-04, M3-05, M3-06, M3-07, M1-10 |
| 65 | M4-06 | My bookings & booking detail | M4-05, M3-08, M3-09 |
| 66 | M4-07 | Saves backend | M2-04, M1-04 |
| 67 | M4-08 | Saves screen | M4-07, M4-03, M4-04 |
| 68 | M4-09 | Rebook service | M4-05, M4-07 |
| 69 | M4-10 | Service reviews | M3-09, M4-06, M4-04 |
| 70 | M4-11 | App Links & deep-link landing | M2-10, M1-11, M4-04 |
| 71 | M5-01 | Business shell & today dashboard | M3-06, M3-07, M2-12 |
| 72 | M5-02 | Unified calendar | M5-01 |
| 73 | M5-03 | Manual booking builder | M5-02, M3-05 |
| 74 | M5-04 | Business bookings & actions | M5-01, M3-06…M3-09 |
| 75 | M5-05 | CRM | M3-02, M5-01 |
| 76 | M5-06 | Reviews management | M4-10 |
| 77 | M5-07 | Business insights | M5-01, M2-09 |
| 78 | M5-08 | Brand activity log | M2-07 |
| 79 | M6-01 | Model tables & eligibility | M1-02, M2-04, M1-01 |
| 80 | M6-02 | Model registration, profile, open call, portfolio | M6-01, M2-08 |
| 81 | M6-03 | Brand professional trust gate | M2-05, M6-01, M1-14, M1-15 |
| 82 | M6-04 | Model Directory | M6-03, M6-02, M2-10 |
| 83 | M6-05 | Castings, sessions, first-casting review | M6-03, M1-15, M2-09, M2-03, M2-10 |
| 84 | M6-07 | Agreements schema & isolation | M6-05 |
| 85 | M6-06 | Applications and invitations | M6-05, M6-04, M6-07 |
| 86 | M6-08 | Offers, counters, approvals | M6-07, M6-06 |
| 87 | M6-09 | Verification adapter | M6-01, M1-04 |
| 88 | M6-10 | Atomic agreement confirmation | M6-08, M6-09, M3-04 |
| 89 | M6-11 | Cancel/amend agreement & session; complete session | M6-10 |
| 90 | M6-12 | Phone-share consent & reveal | M6-10 |
| 91 | M6-13 | Payments, deliverables, fulfillment, disputes | M6-11 |
| 92 | M6-14 | Collaboration reviews (blind) | M6-13, M3-11 |
| 93 | M6-15 | Rights & collaboration media publishing | M6-13, M2-08 |
| 94 | M6-16 | Rebook collaboration | M6-08 |
| 95 | M7-01 | Business collaborations hub & trust gate | M6-03, M6-07, M5-01, M5-02 |
| 96 | M7-02 | Model Directory & profile (business) | M7-01, M6-04, M6-06 |
| 97 | M7-03 | Create/edit casting & review states | M7-01, M6-05 |
| 98 | M7-04 | Applications & offer composer | M7-03, M6-08 |
| 99 | M7-05 | Session & agreement management (business) | M7-04, M6-10, M6-11, M6-12, M6-13, M6-14 |
| 100 | M7-06 | Repeat collaboration invite | M6-16, M7-02 |
| 101 | M7-07 | Model onboarding | M6-02, M1-10 |
| 102 | M7-08 | Model opportunities & apply | M7-07, M6-06 |
| 103 | M7-09 | Model applications & invitations | M7-08, M6-08 |
| 104 | M7-10 | Model collaborations & agreement detail | M7-09, M6-10…M6-14 |
| 105 | M7-11 | Verification UX | M6-09, M7-07 |
| 106 | M7-12 | Model profile, portfolio, open call | M7-07, M6-02, M6-04 |
| 107 | M8-01 | Notifications backend | M3-11, M1-07, M6-13, M6-14 |
| 108 | M8-02 | Flutter notifications | M8-01, M1-11 |
| 109 | M8-03 | Preference center | M8-01 |
| 110 | M8-04 | Safety backend | M1-15 |
| 111 | M8-05 | Flutter safety | M8-04 |
| 112 | M8-06 | Home-visit safety | M4-06, M5-04, M8-05 |
| 113 | M8-07 | Retention events | M3-11, M6-10 |
| 114 | M8-08 | Account management | M1-10, M1-07 |
| 115 | M8-09 | Brand ownership recovery | M2-01, M1-14 |
| 116 | M9-01 | Admin shell & templates | M1-13 |
| 117 | M9-02 | Owner overview | M9-01, M8-07, M3-11 |
| 118 | M9-03 | Accounts & Account 360 | M9-01, M8-04 |
| 119 | M9-04 | Moderation & appeals | M9-03 |
| 120 | M9-05 | First-casting & brand trust review | M9-04, M6-05, M6-03 |
| 121 | M9-06 | Disputes resolution | M9-04, M6-13, M3-09 |
| 122 | M9-07 | CMS basic & reference data | M9-01, M2-20 |
| 123 | M9-08 | Founder invites | M9-01, M2-09 |
| 124 | M9-09 | Promotional Pro grants | M9-08 |
| 125 | M9-10 | Plans & benefit bundles | M9-09 |
| 126 | M9-11 | Flags & config | M9-01, M1-12 |
| 127 | M9-12 | Audit, health, safety dashboards | M9-02 |
| 128 | M9-13 | Recovery review, emergency, restricted export | M9-09, M9-07, M8-09 |
| 129 | M9-14 | Legal documents & eligibility policy | M9-01, M6-01 |
| 130 | M9-15 | Staff management | M1-14 |
| 131 | M10-01 | RLS/Storage/privilege adversarial suite | all backend tasks M1–M9 |
| 132 | M10-02 | Failure, retry, recovery drills | M3-11, M8-01 |
| 133 | M10-03 | Time & DST sweep | M3-03, M5-02 |
| 134 | M10-04 | Performance & load | M4-05, M5-04, M6-10 |
| 135 | M10-05 | Accessibility & RTL audit | M4–M9 UI tasks |
| 136 | M10-06 | Low-bandwidth & low-end QA | M4, M5, M7 UI |
| 137 | M10-07 | Privacy operations | M8-08, M3-01 |
| 138 | M10-08 | Security review & dependency audit | M10-01 |
| 139 | M10-09 | Observability & alerts | M9-12 |
| 140 | M10-10 | Release pipeline | M0-12 |
| 141 | M10-11 | Commerce exclusion verification | M0-12 |
| 142 | M10-12 | E2E suites per role & beta runbooks | M4–M9 |
| 143 | M10-13 | Go/No-Go evidence pack | M10-01…M10-12 |
| 144 | P1-01 | Editorial Collections rail | M9-07, M4-01 |
| 145 | P1-02 | Short video in portfolio | M2-08, M2-18 |
| 146 | P1-04 | Commission ledger | M3-05, M9-12 |
| 147 | P1-05 | Paid digital subscriptions | M9-10 |
| 148 | P1-06 | Featured placement | M2-11, P1-05 |
| 149 | P1-07 | Promoted casting | M6-05, P1-05 |
| 150 | P1-08 | Loyalty offers | M4-09 |
| 151 | P1-09 | Follow & weekly digest | M8-03 |
| 152 | P1-11 | Referral program | M9-08 |
| 153 | P1-12 | Advanced analytics | M8-07, M9-08 |
| 154 | P1-13 | Extra admin roles, bulk grants, SSO | M9-15 |
| 155 | P1-03 | CMS scheduling & review | M9-07, P1-13 |
| 156 | P1-10 | Marketing campaigns | M8-03, P1-13 |
| 157 | P1-14 | CRM bulk import & linking | M5-05 |
