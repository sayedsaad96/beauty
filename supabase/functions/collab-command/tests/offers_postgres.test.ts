import { equal, notEqual } from "node:assert/strict";
import type { CommandDependencies } from "../../_shared/command.ts";
import { connectCommandDatabase } from "../../_shared/db.ts";
import { createCollabCommandCaller } from "../db.ts";
import { createCollabCommandHandler } from "../handler.ts";

const variable = "TEST_OFFER_EDGE_DB_URL";
const databaseUrl =
  Deno.permissions.querySync({ name: "env", variable }).state === "granted"
    ? Deno.env.get(variable)
    : undefined;
const owner = "60300000-0000-4000-8000-000000000001";
const model = "60500000-0000-4000-8000-000000000001";
const casting = "60800000-0000-4000-8000-000000000110";

Deno.test({
  name:
    "M6-08: gateway reuses an invited draft and requires approval of the counter",
  ignore: !databaseUrl,
  async fn() {
    const endpoint = new URL(databaseUrl!);
    if (!["127.0.0.1", "localhost", "[::1]"].includes(endpoint.hostname)) {
      throw new Error("Expected a disposable local database");
    }
    const sql = connectCommandDatabase(endpoint.href);
    const authenticate: CommandDependencies["authenticate"] = (request) =>
      Promise.resolve({
        kind: "authenticated",
        actorId: request.headers.get("authorization") === "Bearer model"
          ? model
          : owner,
        aal: "aal1",
      });
    const handler = createCollabCommandHandler({
      authenticate,
      callCommand: createCollabCommandCaller(sql),
      allowedOrigins: [],
      log: () => {},
    });
    const command = (
      name: string,
      payload: object,
      aggregateId: string | null,
      version: number | null,
    ) => ({
      command: name,
      request_id: crypto.randomUUID(),
      idempotency_key: crypto.randomUUID(),
      aggregate_id: aggregateId,
      expected_version: version,
      payload,
    });
    async function post(body: object, actor = "owner") {
      const response = await handler(
        new Request("https://local.example.invalid/command", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${actor}`,
          },
          body: JSON.stringify(body),
        }),
      );
      return { status: response.status, data: await response.json() };
    }
    const starts = new Date(Date.now() + 4 * 86_400_000).toISOString();
    const ends = new Date(Date.now() + 4 * 86_400_000 + 7_000_000)
      .toISOString();
    const terms = {
      model_window: { starts_at: starts, ends_at: ends },
      venue: {
        type: "STUDIO",
        name: "Gateway studio",
        address_text: "Gateway address",
      },
      compensation: {
        type: "PAID",
        payer: "BRAND",
        payee: "MODEL",
        amount: 500,
        currency: "EGP",
        due_at: ends,
      },
      deliverables: [{
        type: "PHOTO",
        quantity: 1,
        owed_by: "BRAND",
        due_at: ends,
      }],
      responsibilities: {
        brand: ["Provide the studio"],
        model: ["Attend on time"],
      },
      rights: [{ scope: "PORTFOLIO", allowed: true, limits: {} }],
    };
    try {
      const invited = await post(command(
        "casting.inviteModel",
        {
          casting_id: casting,
          model_user_id: model,
          terms,
        },
        null,
        null,
      ));
      equal(invited.status, 200, invited.data.error?.message_key);
      const invitation = JSON.parse(invited.data.next_action);
      const agreement = invitation.agreement_id;
      const draftVersion = invitation.active_version_id;
      const offer = await post(command(
        "collaboration.offerOrCounter",
        { terms },
        agreement,
        2,
      ));
      equal(offer.status, 200, offer.data.error?.message_key);
      equal(offer.data.state, "AWAITING_APPROVALS");
      const versionId = JSON.parse(offer.data.next_action).agreement_version_id;
      equal(versionId, draftVersion);
      const counter = await post(
        command(
          "collaboration.offerOrCounter",
          {
            terms: {
              ...terms,
              compensation: { ...terms.compensation, amount: 600 },
            },
          },
          agreement,
          offer.data.version,
        ),
        "model",
      );
      equal(counter.status, 200, counter.data.error?.message_key);
      const counterVersionId =
        JSON.parse(counter.data.next_action).agreement_version_id;
      notEqual(counterVersionId, versionId);
      const stale = await post(command(
        "collaboration.approveTerms",
        { agreement_version_id: versionId },
        agreement,
        offer.data.version,
      ));
      equal(stale.data.error?.code, "TERMS_VERSION_CHANGED");
      const approved = await post(command(
        "collaboration.approveTerms",
        { agreement_version_id: counterVersionId },
        agreement,
        counter.data.version,
      ));
      equal(approved.status, 200, approved.data.error?.message_key);
      equal(approved.data.state, "AWAITING_VERIFICATION");
    } finally {
      await sql.end();
    }
  },
});
