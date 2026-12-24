# Moderation playbooks

Draft pending OD-08. Owner and Ops must approve response targets, escalation ownership, and appeal policy before the real collaboration gate opens.

| Queue | Review checklist | Handoff |
| --- | --- | --- |
| Reports | Confirm the target and linked reports. Record the evidence, decision code, and a reason the affected user can read. | Assign to Trust & Safety. Send cases requiring independent review to the second-review queue. |
| Rights | Confirm which work, publication, and agreement version the report refers to. Check withdrawals and applicable scopes. | Use the portfolio rights workflow for collaboration publication disputes. |
| Impersonation | Compare the contested public claims and authorized verification references. Record the specific claim that requires action. | Route requests for sensitive verification references through the audited reveal workflow. |
| Privacy | Identify the exposure and the minimum action that limits access. Keep private identifiers out of the decision reason. | Use the appropriate evidence and account-access permissions. |
| Home visit safety | Review the report and the documented interaction. Keep addresses out of notices and the moderation timeline. | Route any booking remedy through the booking workflow. |
| First casting review | Review the brief, location type, schedule, and trust checks. | Use the first-casting review command. |
| Brand trust review | Review the trust checklist and record the reasons for the outcome. | Use the brand trust review command. |
| Ownership recovery | Verify the recovery evidence and record the reviewers who took part. | Use the ownership recovery workflow. |
| Appeals | Read the original decision, linked evidence, and the appellant's statement. Record the rationale and any change to the original case's effect. | Assign to an eligible reviewer who did not make the original decision. Leave the case pending when an independent reviewer is unavailable. |

The queue exposes severity and creation time for prioritization. The internal `moderation_sla_hours` configuration maps each category to response hours by severity. It starts empty pending OD-08. A configured target sets `sla_due_at` from the creation time. Escalation contacts also await OD-08. Staff assign and escalate cases explicitly.

Restricting or suspending an account requires both `MODERATION_DECIDE` and `ACCOUNT_RESTRICT`. The latter also applies when an appeal changes or reverses an account restriction. Moderators record a user-facing reason for every decision or content hide or restore. The safety inbox points to the affected user's decision record, where eligible cases expose `safety.appeal` and existing appeals expose their status.

Restoring a review reapplies its publication rules. A restored portfolio item becomes eligible for a fresh publication, where the existing media workflow checks current rights. Casting moderation changes its discovery visibility and prevents new applications and invitations while the hold is active.
