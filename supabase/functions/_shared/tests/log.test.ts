import { deepStrictEqual, equal } from "node:assert/strict";
import { sanitizeLog } from "../log.ts";

Deno.test("recursively drops sensitive keys without mutating input", () => {
  const input = {
    userName: "secret",
    auth_token: "secret",
    PHONE: "secret",
    profile: [{
      homeAddress: "secret",
      dateOfBirth: "secret",
      selfieUrl: "secret",
      faceImage: "secret",
      authorization: "secret",
      status: "ok",
    }],
  };
  const before = structuredClone(input);
  deepStrictEqual(sanitizeLog(input), { profile: [{ status: "ok" }] });
  deepStrictEqual(input, before);
});
Deno.test("masks Egyptian phone strings with mixed digits and separators", () => {
  const result = sanitizeLog({
    text: "call +٢٠ ١٠٠-١٢٣-٤٥٦٧ or 0100 123 4567",
    other: "ok",
  });
  equal(JSON.stringify(result).includes("١٠٠-١٢٣"), false);
  equal(JSON.stringify(result).includes("0100 123"), false);
  deepStrictEqual(result, {
    text: "call +20********67 or *********67",
    other: "ok",
  });
});

Deno.test("retains safe diagnostic names and redacts known credential aliases", () => {
  deepStrictEqual(
    sanitizeLog({
      commandName: "booking.confirm",
      namespace: "command",
      surface: "android",
      authorizationStatus: "allowed",
      apiKey: "private",
      access_token: "private",
      contactPhoneE164: "+201001234567",
      firstName: "private",
      faceUrl: "private",
    }),
    {
      commandName: "booking.confirm",
      namespace: "command",
      surface: "android",
      authorizationStatus: "allowed",
    },
  );
});
Deno.test("masks long digit sequences and preserves short numbers", () => {
  deepStrictEqual(sanitizeLog({ text: "id 12345678901234567890, count 123" }), {
    text: "id ******************90, count 123",
  });
});

Deno.test("log data remains JSON serializable with database bigint values", () => {
  equal(JSON.stringify(sanitizeLog({ version: 1n })), '{"version":"1"}');
});

Deno.test("preserves only valid request IDs as correlation metadata", () => {
  const id = "12345678-1234-4123-8123-123456789012";
  deepStrictEqual(
    sanitizeLog({
      request_id: id,
      nested: { requestId: id },
      other: "123456789012",
      invalid: { request_id: "call 01001234567" },
    }),
    {
      request_id: id,
      nested: { requestId: id },
      other: "**********12",
      invalid: { request_id: "call *********67" },
    },
  );
});
