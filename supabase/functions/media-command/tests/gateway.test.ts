import { deepEqual, equal } from "node:assert/strict";
import { createMediaGateway } from "../gateway.ts";

Deno.test("portfolio cleanup requires a separate job credential before any effects", async () => {
  const token = "5c".repeat(32);
  let cleanupCalls = 0;
  let userCalls = 0;
  const gateway = createMediaGateway(
    () => {
      userCalls++;
      return Promise.resolve(new Response(null, { status: 204 }));
    },
    () => Promise.resolve(++cleanupCalls),
    token,
  );

  const baseUrl = "https://example.invalid/functions/v1/media-command";
  const callCleanup = (value: string, method = "POST") =>
    gateway(
      new Request(`${baseUrl}/cleanup`, {
        method,
        headers: { Authorization: `Bearer ${value}` },
      }),
    );
  equal((await callCleanup("token-x.y.z")).status, 401);
  equal((await callCleanup("6c".repeat(32))).status, 401);
  equal((await callCleanup(token, "GET")).status, 405);
  equal(cleanupCalls, 0);
  equal((await gateway(new Request(baseUrl))).status, 204);
  equal(userCalls, 1);

  const completed = await callCleanup(token);
  equal(completed.status, 200);
  equal(completed.headers.get("cache-control"), "no-store");
  deepEqual(await completed.json(), { completed: 1 });
});

Deno.test("cleanup is disabled without its credential and handles retryable failures", async () => {
  const token = "0e".repeat(32);
  const request = new Request("https://example.invalid/media-command/cleanup", {
    method: "POST",
    headers: { Authorization: `Bearer ${token}` },
  });
  const userCommand = () =>
    Promise.resolve(new Response(null, { status: 204 }));
  const fail = () => Promise.reject(new Error("internal storage failure"));
  equal((await createMediaGateway(userCommand, fail)(request)).status, 401);
  const retry = await createMediaGateway(userCommand, fail, token)(request);
  equal(retry.status, 503);
  equal(await retry.text(), "");
});
