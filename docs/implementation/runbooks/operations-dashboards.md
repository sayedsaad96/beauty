# Operations dashboards

Use **سجل التدقيق** to filter by the actor, action, target, time or request ID.
The audit search provides a paginated record with permitted before and after
fields, including flag and configuration changes from M9-11. It indicates when
a reason was recorded. Free text, provider responses, contact details and
documents stay in their restricted source records. The underlying audit store
is append-only.

Use **صحة النظام والسلامة** to inspect the queue, view the last scheduler runs,
and review OTP, booking confirmation and storage indicators. Only eligible
OTP events and persisted slot conflicts contribute to the 24-hour counts.
Cron status describes the scheduling job. The recorded command count is
based on stored outcomes. Platform invocation totals and invoices are
available in the Supabase dashboard.

Warning thresholds use `admin_health_thresholds` in the private configuration.
The storage indicator estimates the bytes recorded for tracked media.
OTP and tracked storage cost estimates appear when approved EGP rates are
recorded in `admin_health_cost_rates_egp` as numeric `otp_send` and
`storage_gib_month` values. Use those estimates for planning and reconcile
invoices against the providers.

Safety periods use Cairo calendar boundaries. Closed reports are linked to
decided or closed cases. Time to action is measured from case creation to
decision. The 30-day return count requires an additional qualifying action on
a later Cairo calendar day and uses cohorts that have completed their 30-day
window. The reports exclude marked test activity and show promotion counts.

An Owner with recent MFA can retry a dead-letter event from the health page.
Confirm the selected event and record the reason. The command puts that event
back into the queue and adds an audit entry. If the response is uncertain,
resend the same request from the dialog. Inspect the job status after dispatch.
