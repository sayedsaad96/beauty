export interface OutboxEvent {
  id: string;
  event_type: string;
  aggregate_type: string;
  aggregate_id: string;
  payload: Record<string, unknown>;
  occurred_at: string;
  attempts: number;
  claim_token: string;
}

export interface JobStore {
  claim(): Promise<OutboxEvent[]>;
  complete(event: OutboxEvent): Promise<boolean>;
  fail(event: OutboxEvent): Promise<boolean>;
  sweep(): Promise<Record<string, number>>;
}

// Handlers that introduce side effects must deduplicate by event.id, including
// when processing succeeded but a worker lost its database acknowledgement.
export type OutboxHandler = (event: OutboxEvent) => void | Promise<void>;

export async function dispatchOutbox(
  store: JobStore,
  handlers: ReadonlyMap<string, OutboxHandler>,
) {
  const events = await store.claim();
  const result = { claimed: events.length, completed: 0, failed: 0, stale: 0 };
  for (const event of events) {
    try {
      await handlers.get(event.event_type)?.(event);
      if (await store.complete(event)) result.completed++;
      else result.stale++;
    } catch {
      if (await store.fail(event)) result.failed++;
      else result.stale++;
      continue;
    }
  }
  return result;
}
