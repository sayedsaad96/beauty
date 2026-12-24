# Acceptance-test source inventory

Source tags identify intended coverage only; they are not release evidence.

| AT | Scope | Test layers and sources | Status |
|---|---|---|---|
| AT-01 | P0 | — | P0 missing |
| AT-02 | P0 | — | P0 missing |
| AT-03 | P0 | — | P0 missing |
| AT-04 | P0+P1 | — | P0 missing |
| AT-05 | P0 | — | P0 missing |
| AT-06 | P0 | — | P0 missing |
| AT-07 | P0 (video P1) | — | P0 missing |
| AT-08 | P0 | pgTAP: `supabase/tests/database/collab/m6_15_rights.test.sql`<br>Edge: `supabase/functions/rights-command/tests/postgres.test.ts` | subject coverage, photographer declaration and confirmed rights tagged |
| AT-09 | P0 | — | P0 missing |
| AT-10 | P0 | concurrency: `supabase/tests/concurrency/booking_capacity1.test.ts`, `supabase/tests/concurrency/session_vs_booking.test.ts`<br>Edge: `supabase/functions/booking-command/tests/reservation_postgres.test.ts` | tagged |
| AT-11 | P0 | concurrency: `supabase/tests/concurrency/booking_capacity_n.test.ts`<br>Edge: `supabase/functions/booking-command/tests/reservation_postgres.test.ts` | tagged |
| AT-12 | P0 | concurrency: `supabase/tests/concurrency/booking_first_confirm_wins.test.ts`<br>Edge: `supabase/functions/booking-command/tests/confirmation_postgres.test.ts` | tagged |
| AT-13 | P0 | pgTAP: `supabase/tests/database/booking/m3_07_deposit_refund.test.sql`<br>concurrency: `supabase/tests/concurrency/booking_hold_expiry.test.ts`<br>Edge: `supabase/functions/booking-command/tests/deposit_postgres.test.ts`<br>Edge: `supabase/functions/booking-command/tests/reservation_postgres.test.ts` | tagged |
| AT-14 | P0 | pgTAP: `supabase/tests/database/booking/m3_08_cancel_reschedule.test.sql`<br>concurrency: `supabase/tests/concurrency/booking_reschedule_race.test.ts`<br>Edge: `supabase/functions/booking-command/tests/changes_postgres.test.ts` | tagged |
| AT-15 | P0 | — | P0 missing |
| AT-16 | P0 | pgTAP: `supabase/tests/database/booking/m3_08_cancel_reschedule.test.sql`<br>pgTAP: `supabase/tests/database/booking/m3_09_complete_noshow_dispute.test.sql`<br>Edge: `supabase/functions/booking-command/tests/changes_postgres.test.ts`<br>Edge: `supabase/functions/booking-command/tests/lifecycle_postgres.test.ts` | tagged |
| AT-17 | P0 | Flutter: `test/core/time/cairo_time_test.dart` | tagged |
| AT-18 | P0 | — | P0 missing |
| AT-19 | P1 | — | missing |
| AT-20 | P0 | — | P0 missing |
| AT-21 | P0 | — | P0 missing |
| AT-22 | P0 | — | P0 missing |
| AT-23 | P0 | — | P0 missing |
| AT-24 | P0 | — | P0 missing |
| AT-25 | P0 | — | P0 missing |
| AT-26 | P0 | pgTAP: `supabase/tests/database/collab/m6_07_isolation.test.sql`, `supabase/tests/database/collab/m6_10_confirm_agreement.test.sql`, `supabase/tests/database/collab/m6_11_amend_cancel_session.test.sql`<br>concurrency: `supabase/tests/concurrency/casting_slots.test.ts`, `supabase/tests/concurrency/model_double_confirm.test.ts` | isolation, confirmation, cancellation and amendments tagged |
| AT-27 | P0 | pgTAP: `supabase/tests/database/collab/m6_12_phone_share.test.sql`<br>Edge: `supabase/functions/collab-command/tests/phone_share.test.ts`, `supabase/functions/collab-command/tests/phone_share_postgres.test.ts` | backend consent, revocation and reveal tagged |
| AT-28 | P0 | pgTAP: `supabase/tests/database/collab/m6_13_fulfillment.test.sql`<br>Edge: `supabase/functions/collab-command/tests/fulfillment.test.ts`, `supabase/functions/collab-command/tests/fulfillment_postgres.test.ts` | manual payment and refund backend tagged |
| AT-29 | P0 | pgTAP: `supabase/tests/database/collab/m6_11_amend_cancel_session.test.sql`, `supabase/tests/database/collab/m6_13_fulfillment.test.sql`<br>Edge: `supabase/functions/ops-command/tests/dispute.test.ts` | session completion, delivery, fulfillment and dispute flags tagged |
| AT-30 | P0 | pgTAP: `supabase/tests/database/collab/m6_15_rights.test.sql`<br>Edge: `supabase/functions/rights-command/tests/postgres.test.ts` | rights withdrawal, case decisions and public-copy cleanup tagged |
| AT-31 | P0 | pgTAP: `supabase/tests/database/collab/m6_10_confirm_agreement.test.sql` | confirmation tagged |
| AT-32 | P0 | pgTAP: `supabase/tests/database/collab/m6_10_confirm_agreement.test.sql` | confirmation tagged |
| AT-33 | P0 | — | P0 missing |
| AT-34 | P0 | — | P0 missing |
| AT-35 | P0 | — | P0 missing |
| AT-36 | P0 | pgTAP: `supabase/tests/database/collab/m6_09_verification.test.sql`<br>Edge: `supabase/functions/verification-webhook/tests/handler.test.ts`, `supabase/functions/verification-webhook/tests/postgres.test.ts` | synthetic backend tagged |
| AT-37 | P0 | pgTAP: `supabase/tests/database/collab/m6_09_verification.test.sql`<br>Edge: `supabase/functions/_shared/adapters/verification/fake.test.ts` | synthetic backend tagged |
| AT-38 | P0 | pgTAP: `supabase/tests/database/booking/m3_09_complete_noshow_dispute.test.sql`<br>Edge: `supabase/functions/booking-command/tests/lifecycle_postgres.test.ts` | tagged |
| AT-39 | P0 | pgTAP: `supabase/tests/database/collab/m6_14_reviews.test.sql`<br>Edge: `supabase/functions/review-command/tests/postgres.test.ts`<br>Scheduler: `supabase/tests/fixtures/m6_14_review_cron_local.sql` | backend eligibility, blind reveal, freeze and escalation tagged |
| AT-40 | P0 | pgTAP: `supabase/tests/database/identity/m1_07_account_commands.test.sql`<br>Edge: `supabase/functions/account-command/tests/crypto.test.ts`<br>Edge: `supabase/functions/account-command/tests/postgres.test.ts` | tagged |
| AT-41 | P0 | — | P0 missing |
| AT-42 | P0 | pgTAP: `supabase/tests/database/auth/m1_06_otp_quotas.test.sql`<br>pgTAP: `supabase/tests/database/core/m1_03_command_framework.test.sql`<br>Edge: `supabase/functions/auth-sms-hook/tests/postgres.test.ts` | tagged |
| AT-43 | P0 | — | P0 missing |
| AT-44 | P0 | pgTAP: `supabase/tests/database/core/m3_11_jobs.test.sql`<br>Edge: `supabase/functions/jobs-dispatch/tests/postgres.test.ts` | tagged |
| AT-45 | P1 | — | missing |
| AT-46 | P0+P1 | — | P0 missing |
| AT-47 | P1 | — | missing |
| AT-48 | P1 | — | missing |
| AT-49 | P0 | pgTAP: `supabase/tests/database/identity/m1_02_identity.test.sql` | tagged |
| AT-50 | P0 | pgTAP: `supabase/tests/database/core/m1_03_command_framework.test.sql`<br>pgTAP: `supabase/tests/database/core/m3_11_jobs.test.sql`<br>Edge: `supabase/functions/jobs-dispatch/tests/dispatch.test.ts`<br>Edge: `supabase/functions/system-command/tests/ping.test.ts`<br>Edge: `supabase/functions/system-command/tests/postgres.test.ts`<br>Flutter: `test/core/command/command_client_test.dart`<br>Flutter: `test/core/supabase/supabase_provider_test.dart` | tagged |
| AT-51 | P0 | — | P0 missing |
| AT-52 | P0 | pgTAP: `supabase/tests/database/collab/m6_16_rebook.test.sql`<br>Edge: `supabase/functions/retention-command/tests/rebook_postgres.test.ts` | fresh agreements, review, signatures, rights and confirmation tagged |
| AT-53 | P0 | — | P0 missing |
| AT-54 | P0 | — | P0 missing |
| AT-55 | P0+P1 | — | P0 missing |
| AT-56 | P1 | — | missing |
| AT-57 | P0 | pgTAP: `supabase/tests/database/admin/m1_05_admin_staff.test.sql`<br>Edge: `supabase/functions/system-command/tests/ping.test.ts` | tagged |
| AT-58 | P0 | pgTAP: `supabase/tests/database/core/m1_01_reference_config.test.sql` | tagged |
| AT-59 | P0 | — | P0 missing |
| AT-60 | P0 | — | P0 missing |
| AT-61 | P0+P1 | — | P0 missing |
| AT-62 | P0 | — | P0 missing |
| AT-63 | P0 scope | — | P0 missing |
