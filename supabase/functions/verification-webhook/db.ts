import {
  type connectVerificationDatabase,
  runCommandTransaction,
} from "../_shared/db.ts";
import { callbackResult, type VerificationCallback } from "./handler.ts";

export function createVerificationResultRecorder(
  sql: ReturnType<typeof connectVerificationDatabase>,
) {
  const context = {
    principal: { kind: "provider", provider: "FAKE_LOCAL" },
    scope: "verification.recordResult",
  } as const;
  return async (callback: VerificationCallback, payloadHash: string) => {
    const payload = {
      external_event_id: callback.external_event_id,
      provider_session_id: callback.provider_session_id,
      result: callbackResult(callback),
      reference_media_version: callback.reference_media_version,
      assurance_level: callback.assurance_level ?? null,
      evidence_ref: callback.evidence_ref ?? null,
      checked_at: callback.checked_at,
      source_payload_sha256: payloadHash,
    };
    await runCommandTransaction(sql, context, async (tx) => {
      await tx`select command.verification_record_result(${
        JSON.stringify(payload)
      }::text::jsonb)`;
    });
  };
}
