# Feature flags and app settings

Use **الأعلام والإعدادات** in the admin console as an Owner with `FLAGS_MANAGE`.
The view lists the flags by environment. Only the current installation's
approved flags can be changed. Flag and setting changes require recent TOTP,
the current revision, and a reason. The audit event keeps the actor, request
ID, reason, and before and after values.

## Pause model registration

The approved V1 kill switch is `model_registration_enabled`. In the target
installation, turn it off and confirm the change with a reason. This stops new
model registrations. Existing profiles and agreements remain available.
For M9-13, use the same permission, environment, and row version checks.

Verify the new value in the console and the client-visible flag projection.
Server commands enforce the committed value immediately. Client displays can
show the previous value until the flag cache refreshes. To resume registration,
turn the same flag on with its current revision and record the reason.

## Locked settings

The first casting review, P1 features and billing controls are read-only in
the console. OD-13 stays open until the Owner, Finance and Play policy review
record a decision. A reviewed database change can then record that decision.
Paid subscriptions still require the P1 release, and commission requires OD-14.
Trial duration has no default.

The settings table shows the type and the approved bounds for each editable
number. Changes to private security settings and to the installation's
environment go through a reviewed deployment. Secrets are omitted from the
admin views.
