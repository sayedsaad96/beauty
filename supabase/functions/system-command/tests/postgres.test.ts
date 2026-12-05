import { deepEqual, equal, rejects } from "node:assert/strict";
import {
  connectCommandDatabase,
  createCommandCaller,
} from "../../_shared/db.ts";
import type { VerifiedPrincipal } from "../../_shared/auth.ts";
import { createSystemCommandHandler } from "../handler.ts";

const envName = "TEST_EDGE_COMMAND_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable: envName }).state ===
      "granted"
    ? Deno.env.get(envName)
    : undefined;
const firstActor = "10400000-0000-4000-8000-000000000041";
const secondActor = "10400000-0000-4000-8000-000000000042";

function ping(idempotencyKey: string, payload: Record<string, unknown> = {}) {
  return {
    command: "system.ping",
    request_id: crypto.randomUUID(),
    idempotency_key: idempotencyKey,
    aggregate_id: null,
    expected_version: 1,
    payload,
  };
}

Deno.test({
  name:
    "AT-50: PostgreSQL replay after a client timeout, with one pooled connection across commit and rollback",
  ignore: !databaseUrl,
  async fn() {
    const sql = connectCommandDatabase(databaseUrl!);
    const callCommand = createCommandCaller(sql);
    const committed = Promise.withResolvers<void>();
    const releaseResponse = Promise.withResolvers<void>();
    const key = crypto.randomUUID();
    let holdResponse = true;
    const handler = createSystemCommandHandler({
      authenticate: (request) =>
        Promise.resolve({
          kind: "authenticated",
          actorId:
            request.headers.get("authorization") === "Bearer synthetic-second"
              ? secondActor
              : firstActor,
          aal: "aal1",
        }),
      callCommand: async (...args) => {
        const result = await callCommand(...args);
        if (holdResponse) {
          holdResponse = false;
          committed.resolve();
          await releaseResponse.promise;
        }
        return result;
      },
      allowedOrigins: [],
      log: () => {},
    });
    const server = Deno.serve({
      hostname: "127.0.0.1",
      port: 0,
      onListen: () => {},
    }, handler);
    const url = `http://127.0.0.1:${server.addr.port}`;
    const first = ping(key);
    const timeout = new AbortController();
    const post = (
      body: ReturnType<typeof ping>,
      who = "first",
      signal?: AbortSignal,
    ) =>
      fetch(url, {
        method: "POST",
        headers: {
          authorization: `Bearer synthetic-${who}`,
          "content-type": "application/json",
        },
        body: JSON.stringify(body),
        signal,
      });
    const pendingTimeout = post(first, "first", timeout.signal).then(
      async (response) => {
        throw new Error(
          `Initial request returned ${response.status}: ${await response
            .text()}`,
        );
      },
      (error: Error) => equal(error.name, "TimeoutError"),
    );
    void pendingTimeout.catch(() => {});
    const deadline = setTimeout(
      () =>
        timeout.abort(
          new DOMException("Initial command stalled", "TimeoutError"),
        ),
      15_000,
    );

    async function assertPoolCleared(pid: number) {
      const [row] = await sql<{ pid: number; context: string | null }[]>`
        select pg_backend_pid() as pid, nullif(current_setting('beauty.command_context', true), '') as context
      `;
      deepEqual(row, { pid, context: null });
      await rejects(
        sql`select command.system_ping(${JSON.stringify(first)}::text::jsonb)`,
        {
          message: "COMMAND_CONTEXT_REQUIRED",
        },
      );
    }

    try {
      const [connection] = await sql<{ pid: number; role: string }[]>`
        select pg_backend_pid() as pid, current_user as role
      `;
      equal(connection.role, "edge_command");
      await Promise.race([
        committed.promise,
        pendingTimeout.then(() => {
          throw new Error("The initial command timed out before it committed");
        }),
      ]);
      timeout.abort(
        new DOMException(
          "The client timed out waiting for a response",
          "TimeoutError",
        ),
      );
      await pendingTimeout;
      clearTimeout(deadline);
      releaseResponse.resolve();

      const replay = await post(ping(key));
      equal(replay.status, 200);
      const original = await replay.json();
      equal(original.request_id, first.request_id);
      equal(original.entity_id, firstActor);
      equal(original.state, "OK");
      equal(typeof original.audit_event_id, "string");
      await assertPoolCleared(connection.pid);

      const conflict = await post(ping(key, { changed: true }));
      equal(conflict.status, 400);
      deepEqual((await conflict.json()).error, {
        code: "VALIDATION_ERROR",
        message_key: "IDEMPOTENCY_KEY_REUSED",
        retryable: false,
      });
      await assertPoolCleared(connection.pid);

      for (
        const principal of [
          { kind: "anonymous" },
          { kind: "provider", provider: "test-provider" },
          { kind: "system_job", job: "test-job" },
        ] satisfies VerifiedPrincipal[]
      ) {
        await rejects(
          callCommand(
            "system.ping",
            { principal, scope: "system.ping" },
            ping(key),
          ),
          {
            code: "UNAUTHENTICATED",
          },
        );
      }
      await rejects(
        sql.begin(async (tx) => {
          await tx`
          select set_config('beauty.command_context', ${
            JSON.stringify({
              principal_kind: "authenticated",
              actor_id: firstActor,
              aal: "aal2",
              scope: "system.ping",
              transaction_id: "0",
            })
          }, true)
        `;
          await tx`select command.system_ping(${
            JSON.stringify(first)
          }::text::jsonb)`;
        }),
        { message: "INVALID_COMMAND_CONTEXT" },
      );
      await assertPoolCleared(connection.pid);

      const second = await post(ping(key), "second");
      equal(second.status, 200);
      const secondResult = await second.json();
      equal(secondResult.entity_id, secondActor);
      equal(secondResult.audit_event_id === original.audit_event_id, false);
      deepEqual(await (await post(ping(key))).json(), original);
      await assertPoolCleared(connection.pid);
    } finally {
      clearTimeout(deadline);
      timeout.abort(new DOMException("The client timed out", "TimeoutError"));
      releaseResponse.resolve();
      await server.shutdown();
      await sql.end({ timeout: 2 });
    }
  },
});
