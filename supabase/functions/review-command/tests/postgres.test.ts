import { deepEqual, equal } from "node:assert/strict";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createReviewCommandCaller } from "../db.ts";
import { createReviewCommandHandler } from "../handler.ts";

const variable = "TEST_COLLAB_REVIEW_EDGE_DB_URL";
const url = Deno.permissions.querySync({ name: "env", variable }).state ===
    "granted"
  ? Deno.env.get(variable)
  : undefined;
const actors = {
  brand: "60300000-0000-4000-8000-000000000001",
  model: "60500000-0000-4000-8000-000000000001",
  outsider: "60500000-0000-4000-8000-000000000002",
} as const;
type Actor = keyof typeof actors;

Deno.test({
  name:
    "AT-39 review Edge keeps one review blind and publishes after both submit",
  ignore: !url,
  async fn() {
    const endpoint = new URL(url!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const handler = createReviewCommandHandler({
      authenticate: (request) => {
        const actor = request.headers.get("authorization")?.slice(7) as Actor;
        return Promise.resolve({
          kind: "authenticated",
          actorId: actors[actor],
          aal: "aal1",
        });
      },
      callCommand: createReviewCommandCaller(sql),
      allowedOrigins: [],
      log: () => {},
    });
    const review = (n: number, rating: number) => ({
      command: "review.submitCollaboration",
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: `61400000-0000-4000-8000-0000000000${n}`,
      expected_version: 1,
      payload: { rating, comment: "Synthetic review body" },
    });
    const send = async (actor: Actor, body: ReturnType<typeof review>) => {
      const response = await handler(
        new Request("http://127.0.0.1/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
        }),
      );
      equal(response.headers.get("cache-control"), "no-store");
      const data = await response.json();
      equal(JSON.stringify(data).includes(body.payload.comment), false);
      return { status: response.status, data };
    };
    try {
      equal((await send("outsider", review(36, 5))).status, 403);
      const request = review(36, 3);
      const first = await send("model", request);
      equal(first.data.state, "SUBMITTED_HIDDEN", JSON.stringify(first.data));
      const second = await send("brand", review(36, 5));
      equal(second.data.state, "PUBLISHED", JSON.stringify(second.data));
      deepEqual(await send("model", request), first);
      const unpaired = await send("model", review(32, 4));
      equal(
        unpaired.data.state,
        "SUBMITTED_HIDDEN",
        JSON.stringify(unpaired.data),
      );
    } finally {
      await sql.end({ timeout: 2 });
    }
  },
});
