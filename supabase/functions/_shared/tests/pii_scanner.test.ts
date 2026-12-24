// AT-34, AT-36: Verifies log redaction and analytics event catalogue contain no PII.
import assert from "node:assert/strict";
import { sanitizeLog } from "../log.ts";

Deno.test("AT-34 sanitizeLog strips sensitive PII keys and masks phone sequences", () => {
  const cleaned = sanitizeLog({
    request_id: "11111111-1111-4111-8111-111111111111",
    phone: "+201001234567",
    address_text: "12 Zamalek St",
    dob: "2000-01-01",
    selfie_url: "https://provider.invalid/selfie.jpg",
    note: "Call +201001234567 soon",
    authorization: "Bearer abc.def.ghi",
    password: "synthetic-placeholder",
  }) as Record<string, unknown>;

  assert.equal("phone" in cleaned, false);
  assert.equal("address_text" in cleaned, false);
  assert.equal("dob" in cleaned, false);
  assert.equal("selfie_url" in cleaned, false);
  assert.equal("authorization" in cleaned, false);
  assert.equal("password" in cleaned, false);
  assert.equal(cleaned.request_id, "11111111-1111-4111-8111-111111111111");
  assert.equal(String(cleaned.note).includes("1234567"), false);
  assert.equal(String(cleaned.note).includes("67"), true);
});

Deno.test("AT-34 AT-36 analytics event catalogue forbids PII storage", async () => {
  const doc = await Deno.readTextFile("docs/architecture/analytics-events.md");
  assert.equal(
    doc.includes("never copied to the analytics table"),
    true,
  );
  assert.equal(doc.includes("retention_actor_salt"), true);
  assert.equal(doc.includes("not a sale"), true);
});

Deno.test("AT-36 privacy data-flow inventory documents verification non-storage", async () => {
  const doc = await Deno.readTextFile("docs/architecture/privacy-data-flows.md");
  assert.equal(doc.includes("OD-04"), true);
  assert.equal(doc.includes("OD-02"), true);
  assert.equal(doc.includes("selfie never enters platform buckets"), true);
  assert.equal(doc.includes("blank_expired_home_addresses"), true);
  assert.equal(doc.includes("process_pending_deletions"), true);
});
