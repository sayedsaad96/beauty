# First-party retention events

The outbox worker reads the actor and target from the domain records. Stored facts contain the event name, time, role, keyed actor and entity references, and the synthetic-account flag. The database derives references using the server-only `retention_actor_salt` setting. The reporting view exposes weekly counts to staff with `AUDIT_READ` and AAL2.

| Facts | Source |
|---|---|
| `booking_started`, `booking_confirmed`, `booking_cancelled` | Booking request, confirmation, and cancellation events |
| `manual_booking_created` | Booking created by a professional user in the business app |
| `rebook_service_started`, `rebook_service_confirmed` | Validated service rebook draft and actual confirmation of the new booking |
| `casting_published`, `casting_applied` | Casting publication and submitted applications |
| `offer_created`, `agreement_confirmed`, `rebook_collab_started`, `rebook_collab_confirmed` | Agreement commands and their outbox events |
| `collaboration_completed`, `deliverable_received` | Session completion and recipient acknowledgment of a deliverable |
| `photo_verification_started`, `photo_verification_succeeded`, `photo_verification_failed` | Verification check creation and provider result |
| `invite_claimed`, `onboarding_activated`, `promo_grant_issued`, `promo_grant_expired` | Campaign claim/activation and promotion grant lifecycle |
| `report_submitted` | Creation of a content report |

The aggregate uses confirmed bookings, manual booking creation, casting publication and applications, offers, confirmed agreements, completed collaborations, and received deliverables as meaningful actions. A return must occur on a later Cairo calendar day within the stated window. The 60-day client measure requires two confirmed bookings and counts cohorts that have had the full window. Synthetic data, verification, and promotion facts contribute no activity counts. Profile and service impressions require client instrumentation.

API payloads and user-submitted content are omitted from facts. Reports, names, phones, addresses, images, agreement terms and payment amounts are never copied to the analytics table. A grant represents an entitlement event and is not a sale.
