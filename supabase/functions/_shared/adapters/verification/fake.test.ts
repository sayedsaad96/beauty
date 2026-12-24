import { equal, throws } from "node:assert/strict";
import {
  canUseFakeVerification,
  createFakeVerificationProvider,
} from "./fake.ts";

const local = {
  deploymentEnvironment: "local",
  syntheticFixtures: "true",
  projectUrl: "http://127.0.0.1:54321",
  databaseUrl: "postgresql://edge_command:local@127.0.0.1:5432/postgres",
};

Deno.test("fake verification only creates client data from a committed local session", () => {
  equal(canUseFakeVerification(local), true);
  const provider = createFakeVerificationProvider(local);
  const providerSessionId = `fake-local:${crypto.randomUUID()}`;
  const session = provider.clientSession({
    checkId: crypto.randomUUID(),
    providerSessionId,
    referenceMediaVersion: 1,
  });
  equal(provider.name, "FAKE_LOCAL");
  equal(session.provider_session_id, providerSessionId);
  equal(session.reference_media_version, 1);
});

Deno.test("fake verification rejects hosted and incomplete environments", () => {
  for (
    const config of [
      { ...local, hosted: true },
      { ...local, deploymentEnvironment: "staging" },
      { ...local, syntheticFixtures: "false" },
      { ...local, projectUrl: "https://project.supabase.co" },
      {
        ...local,
        databaseUrl: "postgresql://edge_command:local@db.example.com/postgres",
      },
      { deploymentEnvironment: "local", syntheticFixtures: "true" },
    ]
  ) {
    equal(canUseFakeVerification(config), false);
    throws(() => createFakeVerificationProvider(config));
  }
});
