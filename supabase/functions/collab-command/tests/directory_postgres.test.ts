import { equal, match } from "node:assert/strict";
import { createAttributionSigner } from "../../_shared/attribution.ts";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createLinkCommandCaller } from "../../link-command/db.ts";
import { createLinkCommandHandler } from "../../link-command/handler.ts";
import { createCollabCommandCaller } from "../db.ts";
import { createCollabCommandHandler } from "../handler.ts";

const variable = "TEST_DIRECTORY_EDGE_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const model = "60400000-0000-4000-8000-000000000001";
const brand = "60300000-0000-4000-8000-000000000011";
const actors = {
  brand: "60300000-0000-4000-8000-000000000001",
  manager: "60300000-0000-4000-8000-000000000004",
  model,
};

Deno.test({
  name:
    "AT-22/AT-24: a trusted brand sees signed model thumbnails and shares one quota across endpoints",
  ignore: !databaseUrl,
  async fn() {
    const endpoint = new URL(databaseUrl!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const authenticate: CommandDependencies["authenticate"] = (request) => {
      const role = request.headers.get("authorization")?.slice(
        "Bearer ".length,
      );
      if (role !== "brand" && role !== "manager" && role !== "model") {
        return Promise.resolve({ kind: "anonymous" });
      }
      return Promise.resolve({
        kind: "authenticated",
        actorId: actors[role],
        aal: "aal1",
      });
    };
    const base = { authenticate, allowedOrigins: [], log: () => {} };
    const collab = createCollabCommandHandler({
      ...base,
      callCommand: createCollabCommandCaller(sql, {
        createReadUrl(bucket, path, expiresIn) {
          equal(bucket, "model-media");
          equal(path, "directory/thumb");
          equal(expiresIn, 60);
          return Promise.resolve(
            "https://storage.example.invalid/signed-thumbnail",
          );
        },
      }),
    });
    const links = createLinkCommandHandler({
      ...base,
      callCommand: createLinkCommandCaller(
        sql,
        "https://beauty.example.invalid",
        createAttributionSigner("a".repeat(64)),
      ),
    });
    async function post(
      handler: (request: Request) => Promise<Response>,
      command: string,
      payload: object,
      actor?: keyof typeof actors,
    ) {
      const headers = new Headers({ "content-type": "application/json" });
      if (actor) headers.set("authorization", `Bearer ${actor}`);
      const response = await handler(
        new Request("https://local.example.invalid/command", {
          method: "POST",
          headers,
          body: JSON.stringify({
            command,
            request_id: crypto.randomUUID(),
            idempotency_key: crypto.randomUUID(),
            aggregate_id: null,
            expected_version: null,
            payload,
          }),
        }),
      );
      return { status: response.status, data: await response.json() };
    }
    try {
      const query = { brand_id: brand, has_open_call: true };
      equal((await post(collab, "directory.search", query)).status, 403);
      equal(
        (await post(collab, "directory.search", query, "manager")).status,
        403,
      );
      const searched = await post(collab, "directory.search", query, "brand");
      equal(searched.status, 200, searched.data.error?.message_key);
      equal(
        JSON.parse(searched.data.next_action).items[0].model_user_id,
        model,
      );
      const viewed = await post(collab, "directory.profile", {
        brand_id: brand,
        model_user_id: model,
      }, "brand");
      equal(viewed.status, 200, viewed.data.error?.message_key);
      const profile = JSON.parse(viewed.data.next_action).profile;
      equal(profile.portfolio.length, 1);
      equal(
        profile.profile_photo_url,
        "https://storage.example.invalid/signed-thumbnail",
      );
      equal(profile.portfolio[0].thumbnail_url, profile.profile_photo_url);
      equal(
        "profile_photo_path" in profile ||
          "thumbnail_path" in profile.portfolio[0],
        false,
      );

      const issued = await post(links, "share.createLink", {
        target_type: "MODEL_PROFILE",
        target_id: model,
      }, "model");
      equal(issued.status, 200, issued.data.error?.message_key);
      const path = new URL(issued.data.next_action).pathname;
      match(path, /^\/m\/[0-9a-f]{48}$/);
      const token = path.split("/").at(-1);
      const guest = await post(links, "share.resolve", { token });
      equal(guest.data.state, "SIGN_IN_REQUIRED");
      equal(guest.data.entity_id, "");
      const resolved = await post(links, "share.resolve", {
        token,
        brand_id: brand,
      }, "brand");
      equal(resolved.status, 200, resolved.data.error?.message_key);
      equal(resolved.data.state, "AUTHORIZED");
      const limited = await post(collab, "directory.search", query, "brand");
      equal(limited.status, 429);
      equal(limited.data.error.code, "RATE_LIMITED");
      match(JSON.parse(limited.data.next_action).reset_at, /Z$/);
    } finally {
      await sql.end();
    }
  },
});
