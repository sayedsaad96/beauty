import { equal, ok, rejects } from "node:assert/strict";
import { createLogOnlyProvider } from "../../_shared/adapters/sms/log_only.ts";

const phone = "+201012345678";
const settings = {
  environment: "local",
  synthetic: true,
  hosted: false,
  projectUrl: "http://127.0.0.1:54321",
  databaseUrl: "postgres://edge_command:fixture@127.0.0.1:54322/postgres",
  testPhones: [phone],
};

Deno.test("local SMS logging masks the recipient and blocks unlisted numbers", async () => {
  const lines: string[] = [];
  const provider = createLogOnlyProvider({
    ...settings,
    writeLog: (line) => lines.push(line),
  });
  ok(provider);
  await rejects(provider.send("+201112345678", "رمز 001234"), {
    message: "SMS_TEST_RECIPIENT_NOT_ALLOWED",
  });
  equal(lines.length, 0);
  await provider.send(phone, "رمز 001234");
  equal(lines.length, 1);
  equal(JSON.parse(lines[0]).recipient, "+20********78");
  equal(JSON.parse(lines[0]).message, "رمز 001234");
  equal(lines[0].includes(phone), false);
});

Deno.test("log-only delivery requires explicit synthetic settings and local services", () => {
  for (
    const settingsOverride of [
      { environment: "dev" },
      { environment: "staging" },
      { environment: "prod" },
      { synthetic: false },
      { hosted: true },
      { projectUrl: "https://example.supabase.co" },
      {
        databaseUrl: "postgres://edge_command:fixture@example.invalid/postgres",
      },
      { testPhones: [] },
      { testPhones: ["+15551234567"] },
    ]
  ) {
    equal(
      createLogOnlyProvider({ ...settings, ...settingsOverride }),
      undefined,
    );
  }
});
