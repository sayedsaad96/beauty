import type {
  VerificationClientSession,
  VerificationProvider,
} from "./provider.ts";

export interface FakeVerificationConfig {
  deploymentEnvironment?: string;
  syntheticFixtures?: string;
  hosted?: boolean;
  projectUrl?: string;
  databaseUrl?: string;
}

function loopbackUrl(
  value: string | undefined,
  protocols: readonly string[],
): boolean {
  if (!value) return false;
  try {
    const { hostname, protocol } = new URL(value);
    return protocols.includes(protocol) &&
      (hostname === "localhost" || hostname === "127.0.0.1" ||
        hostname === "[::1]");
  } catch {
    return false;
  }
}

export function canUseFakeVerification(
  config: FakeVerificationConfig,
): boolean {
  return config.deploymentEnvironment === "local" &&
    config.syntheticFixtures === "true" &&
    !config.hosted &&
    loopbackUrl(config.projectUrl, ["http:", "https:"]) &&
    loopbackUrl(config.databaseUrl, ["postgres:", "postgresql:"]);
}

export function createFakeVerificationProvider(
  config: FakeVerificationConfig,
): VerificationProvider {
  if (!canUseFakeVerification(config)) {
    throw new Error("Fake verification is limited to local synthetic fixtures");
  }
  return {
    name: "FAKE_LOCAL",
    clientSession(
      session: VerificationClientSession,
    ): Record<string, string | number> {
      if (
        !/^fake-local:[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
          .test(session.providerSessionId)
      ) {
        throw new Error("Invalid committed fake verification session");
      }
      if (
        !Number.isSafeInteger(session.referenceMediaVersion) ||
        session.referenceMediaVersion < 1
      ) {
        throw new Error("Invalid committed verification reference version");
      }
      return {
        mode: "fake",
        provider: "FAKE_LOCAL",
        check_id: session.checkId,
        provider_session_id: session.providerSessionId,
        reference_media_version: session.referenceMediaVersion,
      };
    },
  };
}
