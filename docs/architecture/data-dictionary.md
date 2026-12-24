# Canonical Data Dictionary — Supabase PostgreSQL V1

**Status:** Binding logical model for migrations. Completes Design v1.6 §12 (which left columns/constraints to "ERD/DDL later") and resolves DOC-05…DOC-07, DOC-21…DOC-25.
**Rules for implementers**
- Names here are canonical. Do not introduce synonyms (`favorites`, `booking_holds`, `reports` are forbidden table names).
- Enums marked **[PRD canonical]** are copied verbatim from PRD v1.4 §7.2 / §9.7 / FR-S04 and must not be extended without a PRD change.
- Enums marked **[proposed]** are implementation enums filling gaps (DOC-24); they may be refined by the Tech Lead before the migration that creates them, never after data exists without a migration plan.
- Tables marked **[added v1.4.1]** were missing from both documents (DOC-23).
- Every table: `id uuid primary key default gen_random_uuid()` unless stated, `created_at timestamptz not null default now()`, and `version int not null default 1` on every aggregate that commands mutate (optimistic concurrency, `expected_version`).
- All instants are `timestamptz` UTC. Money = `numeric(12,2)` + `currency char(3) default 'EGP'`.
- Access codes (detail in `security-model.md`): **PUB** public view for anon/authenticated, **OWN** row owner, **BRD** brand member with permission, **PTY** agreement/booking parties, **ADM** admin staff (aal2 + permission), **PRV** schema `private` (no API access), **CMD** written only by `command.*` functions.

---

## 1. Enums

### 1.1 PRD canonical (do not change)

| Enum | Values | Source |
|---|---|---|
| `booking_status` | `REQUESTED`, `AWAITING_DEPOSIT`, `CONFIRMED`, `COMPLETED`, `REJECTED`, `EXPIRED`, `CANCELLED_BY_CLIENT`, `CANCELLED_BY_BUSINESS`, `NO_SHOW` | PRD §7.2 |
| `deposit_status` | `NOT_REQUIRED`, `REQUIRED`, `INSTRUCTIONS_SHOWN`, `MARKED_SENT`, `VERIFIED_MANUALLY`, `FAILED_OR_DISPUTED`, `REFUND_PENDING`, `REFUNDED` | PRD §7.2 |
| `reservation_kind` | `TEMP_HOLD`, `CONFIRMED_BOOKING`, `CONFIRMED_SESSION` | PRD §16.2 |
| `reservation_status` (= `hold_status` for TEMP_HOLD) | `ACTIVE`, `RELEASED`, `EXPIRED`, `CONSUMED` | PRD §7.2, §16.2 |
| `booking_origin` | `MARKETPLACE_DISCOVERY`, `BRAND_SHARE_LINK`, `MANUAL_EXTERNAL`, `UNKNOWN` | PRD §7.2 |
| `external_channel` | `WHATSAPP`, `PHONE`, `WALK_IN`, `OTHER` (nullable; required iff `MANUAL_EXTERNAL`) | PRD §7.2 |
| `customer_relationship` | `NEW`, `RETURNING`, `UNKNOWN` | PRD §7.2 |
| `execution_mode` | `SEQUENTIAL`, `PARALLEL` | PRD §7.2 |
| `casting_status` | `DRAFT`, `PUBLISHED`, `CLOSED`, `CANCELLED` (FILLED is derived, never stored) | PRD §9.7 |
| `application_status` | `SUBMITTED`, `SHORTLISTED`, `OFFERED`, `COUNTER_PROPOSED`, `DECLINED`, `WITHDRAWN`, `EXPIRED`, `ACCEPTED` | PRD §9.7 |
| `agreement_status` | `DRAFT`, `AWAITING_APPROVALS`, `AWAITING_VERIFICATION`, `READY_TO_CONFIRM`, `CONFIRMED`, `CANCELLED`, `DISPUTED` | PRD §9.7 |
| `session_status` | `SCHEDULED`, `SESSION_COMPLETED`, `CANCELLED` | PRD §9.7 |
| `fulfillment_status` | `OPEN`, `DELIVERY_PENDING`, `FULFILLED`, `DISPUTED`, `CLOSED_BY_RESOLUTION` | PRD §9.7 |
| `payment_status` | `NOT_APPLICABLE`, `AWAITING_PAYMENT`, `MARKED_SENT`, `RECEIVED_CONFIRMED`, `DISPUTED`, `REFUND_PENDING`, `REFUNDED` | PRD §9.7 |
| `deliverable_status` | `AWAITING_DELIVERY`, `LINK_SUBMITTED`, `RECEIVED`, `REVISION_REQUESTED`, `DISPUTED`, `WAIVED` | PRD §9.7 |
| `dispute_status` | `NONE` (read projection only), `OPEN`, `UNDER_REVIEW`, `RESOLVED`, `REJECTED` | PRD §9.7 |
| `rights_scope` | `PORTFOLIO`, `SOCIAL_MEDIA`, `PAID_ADVERTISING`, `OTHER_COMMERCIAL` | PRD FR-CL15 |
| `compensation_type` | `PAID`, `TFP`, `NEGOTIABLE` | PRD FR-CL12 |
| `model_eligibility_state` | `PENDING_REVIEW`, `ADDITIONAL_EVIDENCE_REQUIRED`, `ELIGIBLE`, `INELIGIBLE` | PRD FR-S04 |
| `brand_status` | `DRAFT`, `PUBLISHED`, `PAUSED`, `RESTRICTED` | PRD FR-B01, Design §5.4 |
| `admin_staff_role` (P0) | `OWNER_SUPERADMIN`, `TRUST_SAFETY` | PRD FR-A19 |
| `brand_type` | `MAKEUP_ARTIST`, `BEAUTY_CENTER` | PRD §3.1 |

### 1.2 Proposed implementation enums

| Enum | Values | Notes |
|---|---|---|
| `brand_trust_status` | `NOT_REQUESTED`, `AUTO_CHECKS_PENDING`, `PENDING_REVIEW`, `ACTIVE`, `RESTRICTED`, `REVOKED` | DOC-19 |
| `member_role` | `OWNER`, `MANAGER` | One active `OWNER` per brand |
| `membership_status` | `INVITED`, `ACTIVE`, `REVOKED` | |
| `brand_permission` | `BOOKINGS_VIEW`, `BOOKINGS_MANAGE`, `MANUAL_BOOKING_CREATE`, `DEPOSITS_VERIFY`, `SERVICES_MANAGE`, `PRICING_MANAGE`, `RESOURCES_MANAGE`, `MEDIA_MANAGE`, `CRM_VIEW`, `CRM_CONTACT_VIEW`, `REVIEWS_REPLY`, `COLLAB_DIRECTORY_VIEW`, `COLLAB_CASTING_WRITE`, `SIGN_COLLABORATION`, `COLLAB_FINANCE_ACK`, `COLLAB_CONTACT_VIEW` | Maps FR-B04 + Design §22. Owner-only (never delegable): ownership transfer, member management, brand settings/publish, policies. |
| `resource_type` | `PERSON`, `ROOM`, `CHAIR`, `STUDIO`, `STATION`, `AGGREGATE` | PRD §7.4 |
| `location_mode` | `IN_BRANCH`, `CLIENT_HOME` | FR-B06 |
| `deposit_mode` | `NONE`, `FIXED`, `PERCENT` | |
| `hold_policy` | `NONE`, `HOLD_ON_DEPOSIT` | FR-BO14 per branch_service |
| `casting_visibility` | `PUBLIC_PROFESSIONAL`, `INVITE_ONLY` | DOC-12 |
| `casting_review_state` (derived) | `NOT_REQUIRED`, `PENDING`, `CHANGES_REQUESTED`, `APPROVED`, `REJECTED` | DOC-13 |
| `venue_type` | `STUDIO`, `SALON_PREMISES`, `PROFESSIONAL_VENUE` | No private homes (FR-S06) |
| `application_origin` | `APPLIED`, `INVITED` | |
| `verification_result` | `PENDING`, `PASSED`, `FAILED`, `EXPIRED`, `CANCELLED` | FR-V04 |
| `verification_method` | `LIVENESS_FACE_MATCH`, `APPROVED_ALTERNATIVE` | `APPROVED_ALTERNATIVE` unusable until OD-02 |
| `moderation_category` | `FIRST_CASTING_REVIEW`, `BRAND_TRUST_REVIEW`, `REPORT`, `RIGHTS`, `IMPERSONATION`, `PRIVACY`, `HOME_VISIT_SAFETY`, `APPEAL`, `OWNERSHIP_RECOVERY` | |
| `moderation_case_status` | `OPEN`, `IN_REVIEW`, `CHANGES_REQUESTED`, `PENDING_SECOND_REVIEW`, `DECIDED`, `CLOSED` | |
| `report_status` | `SUBMITTED`, `LINKED_TO_CASE`, `CLOSED` | |
| `severity` | `CRITICAL`, `HIGH`, `MEDIUM`, `NORMAL` | |
| `portfolio_publish_status` | `DRAFT`, `PUBLISHED`, `HIDDEN`, `REMOVED_BY_MODERATION` | |
| `media_status` | `UPLOADING`, `READY`, `REJECTED`, `DELETED` | |
| `service_review_status` | `PUBLISHED`, `HIDDEN_BY_MODERATION` | |
| `collab_review_status` | `SUBMITTED_HIDDEN`, `PUBLISHED`, `FROZEN_BY_DISPUTE`, `HIDDEN_BY_MODERATION` | FR-R05 |
| `grant_status` | `ACTIVE`, `EXPIRED`, `REVOKED` (`EXPIRING_SOON` is derived for UI) | |
| `invite_status` | `ACTIVE`, `EXHAUSTED`, `EXPIRED`, `REVOKED` | |
| `subscription_state` | `FREE`, `TRIAL_ACTIVE`, `TRIAL_EXPIRED`; P1: `PAID_ACTIVE`, `PAID_CANCEL_SCHEDULED`, `PAID_EXPIRED` | Paid states unused while `PAID_SUBSCRIPTIONS` is OFF |
| `benefit_bundle_status` | `DRAFT`, `APPROVED`, `RETIRED` | OD-11 |
| `cms_status` | `DRAFT`, `PUBLISHED`, `ARCHIVED` (P1 adds `IN_REVIEW`, `SCHEDULED`) | FR-A13 |
| `account_status` | `ACTIVE`, `RESTRICTED`, `SUSPENDED`, `DELETION_PENDING` | |
| `restriction_scope` | `ACCOUNT`, `BOOKING_CREATE`, `MODEL_DIRECTORY`, `CASTING_PUBLISH`, `CONTENT_PUBLISH`, `COLLAB_CONFIRM` | FR-A02 |
| `notification_category` | `BOOKING`, `COLLABORATION`, `VERIFICATION`, `REVIEW`, `SAFETY`, `ACCOUNT`, `MARKETING` (P1 sending) | FR-N02/N03 |
| `legal_doc_type` | `TERMS`, `PRIVACY`, `CONTENT_POLICY`, `COLLABORATION_TERMS`, `HOME_VISIT_SAFETY`, `RIGHTS_DECLARATION` | OD-07 |
| `consent_type` | `TERMS`, `PRIVACY`, `ADULT_DECLARATION`, `MARKETING`, `ANALYTICS`, `RIGHTS_DECLARATION` | |
| `attribution_confidence` | `HIGH`, `MEDIUM`, `LOW`, `NONE` | PRD §7.2 note |

---

## 2. Reference & configuration

| Table | Key columns / constraints | Access |
|---|---|---|
| `areas` [added] | `parent_id → areas`, `level` (`GOVERNORATE`,`CITY`,`DISTRICT`), `name_ar`, `name_norm` (= `ar_normalize(name_ar)`), `is_active`, `sort`; unique(`parent_id`,`name_norm`) | PUB read; ADM write |
| `service_categories` [added] | `slug` unique, `name_ar`, `icon_key`, `sort`, `is_active` | PUB read; ADM write |
| `legal_documents` [added] | `doc_type`, `version int`, `locale`, `body_md`, `status` (`DRAFT`,`PUBLISHED`,`RETIRED`), `published_at`; unique(`doc_type`,`locale`,`version`) | PUB read published; ADM write |
| `app_config` [added] | `key text pk`, `id uuid unique` (audit target), `value jsonb`, `value_type`, `description`, `updated_by`, `updated_at`, `version` | PUB read of keys flagged `client_visible`; ADM write of approved keys via command, audited |
| `feature_flags` | `key`, `environment`, `enabled`, `stage` (`P0_CONFIG`,`P1`,`BILLING_GATED`), `locked_reason`, `updated_by`, `version`. Unique (`key`, `environment`). | PUB view of client-visible keys; ADM write of unlocked flags in the installation environment via command |
| `eligibility_policies` [added] | `version int pk`, `rules jsonb`, `status` (`DRAFT`,`APPROVED`,`RETIRED`), `approved_by`, `approved_at`, `legal_ref` | ADM; read by commands |

### App config pilot defaults (OD-10 — tunable, not product decisions)

| Key | Default | Requirement |
|---|---|---|
| `booking_request_ttl_hours` | 24 | FR-BO03/BO14 |
| `hold_ttl_minutes` | 60 | FR-BO03 |
| `no_show_grace_minutes` | 30 | FR-BO08 |
| `command_idempotency_retention_days` | 30 | Days to retain completed command outcomes, minimum 14 |
| `service_completion_dispute_window_hours` | 72 | FR-R03 and the client dispute window after a no-show |
| `collab_review_max_wait_days` | 14 | FR-R05 |
| `collab_review_blind_days` | 7 | FR-R05 |
| `collab_dispute_escalation_days` | 30 | FR-R05 |
| `attribution_ttl_days` | 7 | FR-BO11 |
| `review_min_sample_for_average` | 3 | FR-R06 |
| `signed_url_ttl_seconds` | 300 | §16.3 item 6 |
| `otp_max_per_phone_per_hour` / `otp_max_per_device_per_day` | 5 / 10 | NFR-07, NFR-14 |
| `directory_profile_views_per_brand_per_day` | 200 | FR-CL01, FR-S08 |
| `invites_per_brand_per_day_new` / `_established` | 10 / 40 | FR-CL01 |
| `applications_per_model_per_day` | 20 | FR-CL05 |
| `reports_per_user_per_day` | 20 | FR-S08 |
| `verification_attempts_per_day` | 3 | §4.3 step 5 |
| `verification_validity_days` | 365 | §4.3 step 4 |
| `max_image_bytes` / `max_image_edge_px` | 3 MB / 2048 | FR-B11, ADR-25 |

`billing_approved` defaults to `false` and is private and read-only in the
admin console. The flag resolver requires this decision for `BILLING_GATED`
flags. The V1 database constraint also keeps subscriptions and commission
disabled. The console displays a locked, unset trial duration until billing is
implemented. See the [flags and settings runbook](../implementation/runbooks/flags-config.md).

---

## 3. Identity & accounts

| Table | Key columns / constraints | Access |
|---|---|---|
| `profiles` | `user_id pk → auth.users`, `display_name`, `phone_e164` (copied by trigger from `auth.users`, read-only), `avatar_media_id`, `account_status`, `version` | OWN read/limited update (`display_name`, `avatar_media_id`); BRD sees nothing; ADM |
| `user_roles` | `user_id`, `role` (`CLIENT`,`BRAND_MEMBER`,`MODEL`), `granted_at`, `source`; pk(`user_id`,`role`) | OWN read; CMD write. Informational for the role switcher; never used for authorization alone |
| `user_consents` | `user_id`, `consent_type`, `legal_document_id`, `granted bool`, `granted_at`, `revoked_at`, `source` | OWN read; CMD write; ADM read |
| `account_restrictions` [added] | `subject_type` (`USER`,`BRAND`), `subject_id`, `scope`, `reason_code`, `starts_at`, `ends_at`, `moderation_case_id`, `created_by` | OWN reads active scope, reason and dates; audit and moderation identifiers remain private |
| `user_blocks` [added] | pk(`blocker_user_id`,`blocked_user_id`), `created_at` | OWN; CMD write |
| `engagement_preferences` | `user_id pk`, `booking_transactional` (always true, not editable), `safety_alerts` (always true), `collaboration_operational`, `marketing_opt_in` (default false), `rebook_reminders_opt_in`, `quiet_hours_start`, `quiet_hours_end`, `weekly_marketing_cap`, `updated_at` | OWN via `retention.updatePreferences` |
| `private.push_devices` | `user_id`, `token_ciphertext`, `token_fingerprint` unique, `platform`, `app_version`, `last_seen_at`, `revoked_at` | PRV (Edge only) |

---

## 4. Brands, branches, catalog, resources

| Table | Key columns / constraints | Access |
|---|---|---|
| `brands` | `brand_type`, `name`, `slug` unique (lowercase, `[a-z0-9-]{3,40}`), `description`, `logo_media_id`, `cover_media_id`, `whatsapp_e164`, `primary_area_id`, `brand_status`, `trust_status brand_trust_status`, `published_at`, `version` | PUB via `v_public_brands` when `PUBLISHED`; BRD |
| `brand_memberships` | `brand_id`, `user_id`, `member_role`, `status`, `invited_by`, `invite_token_hash`, `invite_expires_at`, `accepted_at`; unique(`brand_id`,`user_id`); partial unique one `OWNER` `ACTIVE` per brand; V1: a user may be `OWNER` of at most one brand | OWN; BRD (owner sees all members) |
| `branch_permissions` | `membership_id`, `branch_id` (null = all branches), `permission brand_permission`; unique(`membership_id`,`branch_id`,`permission`) | BRD owner; member reads own |
| `brand_trust_checks` | `brand_id`, `check_type` (`PHONE_VERIFIED`,`PROFILE_COMPLETE`,`SERVICE_PUBLISHED`,`LOCATION_SET`,`PORTFOLIO_MIN`,`RISK_SIGNALS`,`ADMIN_REVIEW`), `result` (`PASS`,`FAIL`,`PENDING`), `evidence jsonb` (non-sensitive), `checked_at`, `checked_by` | BRD owner read; ADM |
| `brand_ownership_recovery_requests` [added] | `brand_id`, `requester_user_id`, `claimed_new_phone`, `evidence_refs jsonb`, `status` (`SUBMITTED`,`IN_REVIEW`,`PENDING_SECOND_REVIEW`,`APPROVED`,`REJECTED`), `first_reviewer_id`, `second_reviewer_id` (≠ first, ≠ requester), `decided_at` | requester OWN; ADM |
| `branches` | `brand_id`, `name`, `area_id`, `address_text`, `timezone` default `Africa/Cairo`, `is_primary`, `status` (`ACTIVE`,`INACTIVE`), `accepts_home_service`, `version`; unique(`brand_id`,`id`) for composite FKs | PUB via view (no internal notes); BRD |
| `branch_working_hours` | `branch_id`, `weekday 0..6`, `opens_at time`, `closes_at time`; check `closes_at > opens_at` | PUB; BRD |
| `time_blocks` | `brand_id`, `branch_id`, `resource_id` (null = whole branch), `start_at`, `end_at`, `reason_code` (`CLOSED`,`BREAK`,`HOLIDAY`,`OTHER`), `note`, `created_by`; check `end_at > start_at` | BRD; availability SQL |
| `coverage_zones` | `branch_id`, `area_id`, `travel_fee_amount`, `travel_buffer_min`, `is_active`; unique(`branch_id`,`area_id`) | PUB; BRD |
| `services` | `brand_id`, `category_id`, `name`, `description`, `is_active`, `version` | PUB; BRD |
| `policies` | `brand_id`, `version int`, `cancellation_rules jsonb`, `reschedule_rules jsonb`, `refund_rules jsonb`, `deposit_instructions_text`, `status` (`ACTIVE`,`RETIRED`); immutable once used by a booking | PUB (active); BRD |
| `branch_services` | `brand_id`, `branch_id`, `service_id`, `price_amount`, `currency`, `duration_min`, `prep_buffer_min`, `cleanup_buffer_min`, `location_modes location_mode[]`, `requires_approval bool`, `deposit_mode`, `deposit_value`, `hold_policy`, `max_quantity`, `policy_id`, `is_active`, `version`; composite FK (`brand_id`,`branch_id`) and (`brand_id`,`service_id`) | PUB; BRD |
| `resources` | `brand_id`, `branch_id`, `resource_type`, `name`, `capacity_units int check ≥1`, `linked_user_id`, `is_active`, `version` | BRD |
| `resource_capacity_rules` | `branch_service_id`, `resource_type`, `resource_id` (optional pin), `units_per_quantity int ≥1`, `is_required`; meaning: "to perform one unit of this branch service you need N units of a resource of this type" (DOC-21) | BRD |
| `resource_reservations` | `resource_id`, `brand_id`, `branch_id`, `units ≥1`, `start_at`, `end_at`, `period tstzrange generated [start,end)`, `is_exclusive bool` (kept synchronized with resource capacity for future or in-progress ACTIVE reservations when capacity changes; past ACTIVE history retains its flag), `reservation_kind`, `reservation_status`, `hold_expires_at` (required iff `TEMP_HOLD`), `source_type` (`BOOKING_ALLOCATION`,`SESSION_REQUIREMENT`), `source_id`; **EXCLUDE USING gist (`resource_id` WITH =, `period` WITH &&) WHERE (`is_exclusive` AND `reservation_status` = 'ACTIVE')**; check `end_at > start_at` | CMD only; BRD read via calendar view |

---

## 5. Bookings & attribution

| Table | Key columns / constraints | Access |
|---|---|---|
| `service_bookings` | `code` (short, unique), `brand_id`, `branch_id`, `client_user_id` (null for manual), `brand_customer_id`, `booking_status`, `booking_origin` (immutable), `external_channel` (check: not null iff origin = `MANUAL_EXTERNAL`), `customer_relationship`, `location_mode`, `client_area_id`, `scheduled_start_at`, `scheduled_end_at`, `currency`, `subtotal_snapshot`, `travel_fee_snapshot`, `total_snapshot`, `policy_id`, `policy_version`, `requires_approval_snapshot`, `request_expires_at`, `created_via` (`CLIENT_APP`,`BUSINESS_APP`), `created_by_user_id`, `rebook_of_booking_id`, `completed_at`, `client_completion_ack_at`, `review_eligible_at`, `version` | PTY (client sees own); BRD (branch-scoped) |
| `booking_items` | `booking_id`, `branch_service_id`, `quantity`, `start_at`, `end_at`, `execution_mode`, `schedule_group_id`, `predecessor_item_id`, `service_snapshot jsonb`, `unit_price_snapshot`, `duration_snapshot`, `deposit_snapshot` | PTY; BRD |
| `booking_item_allocations` | `booking_item_id`, `resource_id`, `units`, `reserved_start_at`, `reserved_end_at`, `resource_reservation_id` | BRD |
| `booking_private_details` [added] | `booking_id pk`, `address_text`, `address_notes`, `contact_phone_e164` | client OWN; BRD with `BOOKINGS_MANAGE` **only when** status ∈ {`CONFIRMED`,`COMPLETED`} and location = `CLIENT_HOME` (FR-S11) |
| `booking_deposits` | `booking_id pk`, `amount_snapshot`, `deposit_status`, `instructions_snapshot`, `marked_sent_at`, `payment_reference` (optional, ≤ 60 characters), `verified_by`, `verified_at`, `refund_dispute_id` (same booking), `version` | PTY; BRD `DEPOSITS_VERIFY` |
| `booking_events` | `booking_id`, `event_type`, `from_status`, `to_status`, `actor_user_id`, `actor_kind`, `reason_code`, `note`, `request_id` | PTY (filtered); BRD; append-only |
| `booking_disputes` [added] | `booking_id`, `opened_by`, `dispute_status`, `reason_code`, `resolution_code`, `resolved_by`, `resolved_at` | PTY; ADM |
| `booking_source_attributions` | `booking_id pk`, `first_touch jsonb`, `last_touch jsonb`, `share_link_id`, `campaign_code`, `attribution_confidence`, `attribution_policy_version`, `commission_eligible bool default false` | BRD read (no client data of other brands); ADM |
| `attribution_policy_versions` | `version pk`, `rules jsonb`, `effective_at` | ADM |
| `rebook_source_links` | `new_booking_id` / `new_agreement_id`, `source_type` (`BOOKING`,`SAVED_BRAND`,`SAVED_LOOK`,`AGREEMENT`), `source_id`. A rebooked collaboration points to one prior agreement for the same brand and model. | PTY scoped to both agreements for collaborations |
| `share_links` [added] | `token` (≥128-bit random, url-safe) unique, `target_type` (`BRAND`,`PORTFOLIO_ITEM`,`MODEL_PROFILE`,`CASTING`), `target_id`, `created_by`, `revoked_at`; at most one active share token per target. Public look links resolve only while the item and its brand are published with valid rights | creator; current links for published brands/looks are shareable from their public projections; resolution via Edge |
| `private.command_idempotency` | pk(`actor_id`,`command`,`idempotency_key`), `request_fingerprint`, `response jsonb`, `created_at` | PRV |

`service_bookings.deposit_hold_expires_at` records the deadline for bookings awaiting a deposit, including services with no resource allocations. `private.booking_deposit_expiries` stores the booking version immediately before a system sweep so late verification can detect intervening changes.

---

## 6. CRM

| Table | Key columns / constraints | Access |
|---|---|---|
| `brand_customers` | `brand_id`, `display_name`, `phone_e164` (nullable), `phone_source` (`CLIENT_ACCOUNT`,`ENTERED_BY_BRAND`; null when phone absent), `linked_user_id` (only for a separate in-app record belonging to that verified user; never link or merge an external record by phone in V1); unique (`brand_id`,`linked_user_id`) for non-erased in-app records where linked_user_id is not null, `collection_purpose` (`BOOKING_MANAGEMENT`), `created_via`, `erased_at` | BRD `CRM_VIEW` (phone column requires `CRM_CONTACT_VIEW`; branch managers see only customers with bookings in their branches) |
| `customer_consents` | `brand_customer_id`, `consent_type` (`CONTACT_FOR_BOOKING`,`REMINDERS`), `granted`, `recorded_by`, `recorded_at` | BRD |
| `brand_customer_notes` | `brand_customer_id`, `branch_id`, `body` (≤ 500 chars, non-sensitive guidance shown in UI), `created_by` | BRD `CRM_VIEW` |

---

## 7. Models, verification

| Table | Key columns / constraints | Access |
|---|---|---|
| `model_profiles` | `user_id pk`, `display_name`, `area_id`, `bio`, `profile_photo_media_id`, `work_types text[]`, `compensation_preference`, `eligibility_state`, `directory_visible bool`, `status` (`ACTIVE`,`RESTRICTED`,`SUSPENDED`), `adult_declared_at`, `version` | OWN; BRD with active trust + `COLLAB_DIRECTORY_VIEW` via `v_model_directory`; never anon/client |
| `private.model_birthdates` [added] | `user_id pk`, `date_of_birth` | PRV (eligibility computation only) |
| `model_portfolio_items` | `model_user_id`, `media_asset_id`, `caption`, `work_type`, `sort`, `is_hidden`, `source` (`SELF`,`COLLABORATION`) | OWN; trusted BRD via directory view (signed URLs) |
| `model_open_calls` | `model_user_id` unique (one row per model), `project_types text[]`, `area_ids uuid[]`, `availability_note`, `compensation_type`, `bio`, `is_active`, `updated_at` | OWN; trusted BRD |
| `verification_checks` | `subject_user_id`, `purpose` (`FIRST_AGREEMENT`,`RECHECK`,`OPTIONAL_EARLY`), `method`, `provider`, `assurance_level`, `result`, `reference_media_version`, `provider_session_id` unique, `checked_at`, `expires_at`, `evidence_ref` (non-sensitive) | OWN (status only); ADM (no images); CMD |
| `private.webhook_inbox` | `provider`, `external_event_id` unique, `signature_valid`, `received_at`, `processed_at`, `payload_hash` | PRV |

---

## 8. Collaborations

| Table | Key columns / constraints | Access |
|---|---|---|
| `castings` | `brand_id`, `branch_id`, `created_by`, `title`, `description`, `work_type`, `venue_type`, `venue_name`, `venue_address_text`, `area_id`, `starts_at`, `ends_at`, `model_slots ≥1`, `compensation_type`, `compensation_summary`, `visibility`, `casting_status`, `revision int`, `published_at`, `closed_at`, `version` | trusted BRD; eligible models via `v_model_castings` (published, approved, not restricted); never anon/client |
| `casting_applications` | `casting_id`, `model_user_id`, `origin`, `application_status`, `note` (≤ 300), `version`; unique(`casting_id`,`model_user_id`) | applicant OWN; BRD |
| `collaboration_sessions` | `casting_id` unique, `brand_id`, `branch_id`, `starts_at`, `ends_at`, `completed_at`, `session_status`, `version` | BRD; models with an agreement (limited columns) |
| `session_resource_requirements` [added] | `session_id`, `resource_id`, `units`; the shared studio reserved once per session | BRD |
| `collaboration_agreements` | `session_id`, `application_id`, `model_user_id`, `brand_id`, `agreement_status`, `active_version_id`, `confirmed_version_id`, `confirmed_at`, `version`; unique(`session_id`,`model_user_id`); agreements disputed after confirmation still occupy a casting slot until authorized release | PTY (that model + BRD) — never other models |
| `agreement_versions` | `agreement_id`, `version_no`, `terms jsonb` (model window, venue, compensation, payer, payee, amount, currency, due, TFP deliverables, responsibilities), `created_by`; immutable (trigger blocks update/delete) | PTY |
| `agreement_signatures` | `agreement_version_id`, `party` (`BRAND`,`MODEL`), `actor_user_id`, `signed_at`; unique(`agreement_version_id`,`party`) | PTY |
| `agreement_rights` | `agreement_version_id`, `scope rights_scope`, `allowed bool` (default false for `PAID_ADVERTISING`,`OTHER_COMMERCIAL`), `limits jsonb` | PTY |
| `agreement_rights_withdrawals` | `agreement_id`, `agreement_version_id`, `scope`, `actor_user_id`, `reason_text`, `withdrawn_at`. A withdrawal applies to a scope on the agreement and retains the signed grant for reference. | PTY and moderator projection omit the private reason |
| `phone_share_consents` [added] | `agreement_id`, `party_user_id`, `granted_at`, `revoked_at`; unique(`agreement_id`,`party_user_id`); a private identity epoch invalidates consent when the verified number changes | PTY; after confirmation, the model and the brand signer of the confirmed version share their own verified numbers independently. Only `collab.revealContact` reveals a consenting counterparty's number. |
| `model_busy_slots` | `agreement_id`, `model_user_id`, `period tstzrange`, `status` (`ACTIVE`,`RELEASED`); **EXCLUDE (`model_user_id` WITH =, `period` WITH &&) WHERE status = 'ACTIVE'** | CMD; OWN read |
| `agreement_payment_events` | `agreement_id`, `event_type` (`MARKED_SENT`,`RECEIVED_CONFIRMED`,`DISPUTED`,`REFUND_PENDING`,`REFUNDED`), `installment_no`, `amount`, `actor_user_id`. Commands record manual acknowledgements using the confirmed compensation amount. | model; brand finance permission |
| `agreement_payment_summaries` | `agreement_id pk`, `payment_status`, `version` | PTY |
| `collaboration_deliverables` | `agreement_id`, `deliverable_type`, `quantity`, `due_at`, `owed_by` (`BRAND`,`MODEL`), `deliverable_status`, `external_url` (https only), `submitted_at`, `received_at`, `revision_note`, `version` | PTY |
| `agreement_fulfillments` | `agreement_id pk`, `fulfillment_status`, `due_at`, `version` | PTY |
| `fulfillment_events` | `agreement_id`, `event_type`, `actor_user_id`, `note` | PTY; append-only |
| `agreement_disputes` | `agreement_id`, `opened_by`, `dispute_status`, `reason_code`, `reason_text`, `affects_reviews`, `affects_capacity`, optional `deliverable_id`, `review_started_by`, `review_started_at`, `resolution_code`, `resolution_reason`, `resolved_by`, `resolved_at` | PTY; ADM with moderation permission |

---

## 9. Reviews, media, portfolio

| Table | Key columns / constraints | Access |
|---|---|---|
| `service_reviews` | `booking_id` unique, `brand_id`, `branch_id`, `client_user_id`, `rating 1..5`, `body`, `status` | PUB via view (no client phone; first name + initial); author OWN |
| `service_review_responses` [added] | `review_id pk`, `brand_id`, `body`, `responded_by` | PUB; BRD `REVIEWS_REPLY` |
| `collaboration_reviews` | `agreement_id`, `from_party`, `from_user_id`, `to_party`, `rating`, `body`, `status`, `eligible_at`, `submitted_at`, `published_at`. A unique agreement and author-party pair allows one review per side. | authors during the blind window, published reviews on authorized professional profiles, moderation staff |
| `private.collaboration_review_gates` | `agreement_id`, `eligible_at`, `blind_until`. The command stores one shared opening time and deadline per eligible agreement. | PRV |
| `media_assets` | `owner_type` (`BRAND`,`MODEL`,`USER`,`PLATFORM`), `owner_id`, `bucket`, `path_full`, `path_thumb`, `mime`, `bytes`, `width`, `height`, `content_hash`, `status`, `uploaded_by` | owner; CMD |
| `portfolio_items` | `brand_id`, `media_asset_id`, `title`, `caption`, `category_id`, `publish_status`, `source` (`SELF_OWNED`,`COLLABORATION`), `source_agreement_id`, `rights_evidence_id`, `public_path` (unique opaque prefix per publication generation for `full.webp`/`thumb.webp`; cleared on withdrawal), `sort`, `published_at` | PUB when `PUBLISHED`; BRD |
| `portfolio_service_links` | pk(`portfolio_item_id`,`branch_service_id`); trigger rejects cross-brand links | PUB; BRD |
| `rights_evidence` | `portfolio_item_id`, `kind` (`SELF_DECLARATION`,`AGREEMENT_RIGHTS`), `declaration_doc_version`, `agreement_version_ids uuid[]`, `all_subjects_consented bool`, `photographer_rights_declared bool`, `created_by` | BRD; ADM |
| `private.collaboration_media_subjects` | `media_asset_id`, `session_id`, `model_user_ids`, `declared_by`, `created_at`. The asset's declared roster binds all portfolio items that use it. | PRV with a scoped media-management projection |
| `private.portfolio_rights_reports` | `case_id`, `report_id`, `item_id`, `asset_id`, `evidence_id`. Links a rights case to the exact asset and publication evidence reported. | PRV |

---

## 10. Safety & operations

| Table | Key columns / constraints | Access |
|---|---|---|
| `content_reports` | `reporter_user_id`, `target_type` (`USER`,`BRAND`,`MODEL_PROFILE`,`PORTFOLIO_ITEM`,`CASTING`,`SERVICE_REVIEW`,`COLLAB_REVIEW`,`BOOKING`,`SESSION`,`AGREEMENT`), `target_id`, `reason_code`, `note`, `report_status`, `moderation_case_id` | reporter OWN (status only); ADM |
| `moderation_cases` | `case_code`, `category`, `severity`, `target_type`, `target_id`, `case_status`, `decision_code`, `decision_reason`, `assigned_to`, `decided_by`, `decided_at`, `second_reviewer_id`, `appeal_of_case_id`, `version` | ADM; subject sees decision + appeal path via `v_my_moderation_decisions` |
| `audit_events` | `request_id`, `actor_user_id`, `actor_kind` (`USER`,`ADMIN`,`SYSTEM`,`PROVIDER`), `action_code`, `target_type`, `target_id`, `reason_code`, `reason_text`, `before jsonb`, `after jsonb` (PII-minimized) | ADM read; append-only (trigger rejects UPDATE/DELETE; no grants) |
| `private.admin_sensitive_reveals` | `audit_event_id`, actor and target identifiers, kind, source revision, `expires_at`; revealed values are omitted | Audited `SENSITIVE_REVEAL` command with fresh MFA and a 60-second replay window |
| `private.outbox_events` | `event_type`, `aggregate_type`, `aggregate_id`, `payload jsonb`, `occurred_at`, `available_at`, `attempts`, `status` (`PENDING`,`PROCESSING`,`DONE`,`DEAD`), `last_error` | PRV |
| `private.rate_limit_buckets` [added] | pk(`bucket_key`,`window_start`), `count` | PRV |

---

## 11. Plans, grants, admin, CMS

| Table | Key columns / constraints | Access |
|---|---|---|
| `pricing_plans` | `code` (`FREE`,`PROFESSIONAL_PRO`), `audience` (`BRAND`), `status` | PUB read; ADM |
| `benefit_bundles` [added] | `code`, `version`, `revision`, `status`, `limits jsonb` (`portfolio_published_max`, `branches_max`, `managers_max`, `castings_published_per_month`, `insights_level`), `approved_by`, `approved_at`, `approval_ref`. Unique (`code`, `version`); `revision` controls concurrent edits to a single version. | PUB read approved; ADM |
| `private.benefit_bundle_od11_approvals` | `bundle_id` references the exact Pro version. `limits`, `approval_ref`, `decision_date`, `decided_by` record the Owner's OD-11 decision. | PRV, recorded through a reviewed database change |
| `plan_entitlements` | `plan_id`, `benefit_bundle_id` | PUB read; ADM |
| `subscription_states` | `brand_id` unique, `plan_id`, `state`, `trial_started_at`, `trial_expires_at`, `paid_verified_until` (P1), `version` | BRD owner; ADM |
| `promotion_grants` | `target_type` (`BRAND`,`USER`), `target_id`, `benefit_bundle_id`, `bundle_version`, `starts_at`, `expires_at`, `grant_status`, `reason`, `source` (`MANUAL_ADMIN`,`FOUNDER_INVITE`), `invite_claim_id`, `issued_by`, `idempotency_key`, `revoked_by`, `revoked_reason`; exclusion: no two `ACTIVE` grants overlap for the same target | target owner read; ADM |
| `campaign_invites` | `code_hash` unique, `code_hint` (last 4), `invitation_batch_id`, `campaign_id`, `target_role` (`MAKEUP_ARTIST`,`BEAUTY_CENTER`,`MODEL`), `seat_limit`, `seats_claimed`, `expires_at`, `invite_status`, `created_by` | ADM |
| `campaign_invite_claims` | `invite_id`, `user_id`, `brand_id`, `claimed_at`, `activated_at`; unique(`invite_id`,`user_id`) | claimant OWN; ADM |
| `campaign_attributions` | `claim_id`, `event` (`CLAIMED`,`ACTIVATED`,`GRANTED`,`EXPIRED`), `occurred_at` | ADM |
| `admin_staff_memberships` | `user_id pk`, `staff_role`, `status` (`ACTIVE`,`SUSPENDED`,`REVOKED`), `created_by` | ADM (owner manages) |
| `admin_permission_grants` | `user_id`, `permission` (e.g. `MODERATION_DECIDE`, `CASTING_REVIEW`, `ACCOUNT_RESTRICT`, `CMS_PUBLISH`, `GRANTS_MANAGE`, `INVITES_MANAGE`, `FLAGS_MANAGE`, `AUDIT_READ`, `SENSITIVE_REVEAL`, `RECOVERY_REVIEW`, `STAFF_MANAGE`), `granted_by`, `revoked_at` | ADM |
| `editorial_collections` | `title`, `subtitle`, `cover_media_id`, `placement` (`HOME_HERO`,`HOME_BANNER`,`COLLECTION`), `area_scope uuid[]`, `status cms_status`, `rights_verified bool`, `publish_reason`, `published_by`, `published_at`, `version` | PUB when published; ADM |
| `editorial_items` | `collection_id`, `item_type` (`PORTFOLIO_ITEM`,`BRAND`,`CATEGORY`,`PLATFORM_MEDIA`), `item_id`, `sort` | PUB; ADM |
| `fee_ledger` (P1) | not created in V1 migrations | — |

Owner-only plan commands in `ops-command` require recent MFA. A Pro approval
requires an OD-11 record whose evidence reference and limits match the exact
draft. Approval can also update the matching plan mapping via `apply_to_plan`.
Approving a draft that is already mapped makes that version available to the
plan. Replace a mapped version before retiring it. Existing grants keep their
pinned version until they expire or are revoked.

`v_admin_pricing_plans` shows the mapped version and billing flag.
`v_admin_benefit_bundles` shows draft and historical versions.
`admin_benefit_bundle_impact` compares current usage across brands to the
candidate limits. Its counts include brands with grants pinned to other
versions and the preview makes no changes to their entitlements or records.

---

## 12. Retention & notifications

| Table | Key columns / constraints | Access |
|---|---|---|
| `user_saves` | pk(`user_id`,`target_type`,`target_id`), `target_type` (`BRAND`,`LOOK`), `created_at` | OWN |
| `private.retention_event_facts` | `event_name`, `actor_ref` and `entity_ref` (keyed references), `actor_role`, `occurred_at`, `is_test`; unique per event name, actor, role and entity | Jobs write; AAL2 staff with `AUDIT_READ` read aggregated cohorts |
| `notifications` | `user_id`, `category`, `template_key`, `target_type`, `target_id`, `read_at`, `event_id`; unique(`user_id`,`event_id`) | OWN read and `read_at` update; Realtime enabled |
| `private.notification_push_attempts` | One attempt per inbox entry and device, tied to the device registration version | Jobs only |

## 13. Explicitly not created in V1

`booking_holds`, `favorites`, `reports`, `fee_ledger`, `invoices`, `refund_adjustments`, `growth_campaigns`, `admin_action_requests`, `notification_campaign_jobs`, `effective_entitlement_cache`, and any `commerce.*`, `products`, `orders`, `cart`, `sellers`, `inventory` table (FR-SC01, AT-63).
