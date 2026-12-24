import { type ErrorCode, isRetryable } from "./errors.ts";

export interface CommandRequest<T> {
  command: string;
  request_id: string;
  idempotency_key: string;
  aggregate_id: string | null;
  expected_version: number | null;
  payload: T;
}

export interface CommandSuccess {
  request_id: string;
  entity_id: string;
  state: string;
  version: number;
  next_action: string | null;
  audit_event_id: string;
}

export interface CommandFailure {
  error: {
    code: ErrorCode;
    message_key: string;
    retryable: boolean;
    missing?: string[];
    conflicts?: string[];
  };
  next_action?: string;
}

export function ok(response: CommandSuccess): CommandSuccess {
  return {
    request_id: response.request_id,
    entity_id: response.entity_id,
    state: response.state,
    version: response.version,
    next_action: response.next_action,
    audit_event_id: response.audit_event_id,
  };
}

export function fail(
  code: ErrorCode,
  message_key: string,
  next_action?: string,
): CommandFailure {
  return {
    error: { code, message_key, retryable: isRetryable(code) },
    ...(next_action === undefined ? {} : { next_action }),
  };
}
