import type { SmsProvider } from "./provider.ts";

interface LogOnlyOptions {
  environment: string | undefined;
  synthetic: boolean;
  hosted: boolean;
  projectUrl: string | undefined;
  databaseUrl: string | undefined;
  testPhones: readonly string[];
  writeLog?: (line: string) => void;
}

function isLoopback(
  value: string | undefined,
  protocols: readonly string[],
): boolean {
  if (!value) return false;
  try {
    const url = new URL(value);
    return protocols.includes(url.protocol) &&
      ["127.0.0.1", "localhost", "[::1]"].includes(url.hostname);
  } catch {
    return false;
  }
}

export function createLogOnlyProvider(
  options: LogOnlyOptions,
): SmsProvider | undefined {
  if (
    options.environment !== "local" || !options.synthetic || options.hosted ||
    !isLoopback(options.projectUrl, ["http:", "https:"]) ||
    !isLoopback(options.databaseUrl, ["postgres:", "postgresql:"]) ||
    !options.testPhones.length ||
    options.testPhones.some((phone) => !/^\+20[0-9]{10}$/.test(phone))
  ) return;

  const testPhones = new Set(options.testPhones);
  const writeLog = options.writeLog ?? console.log;
  const allowsRecipient = (phone: string) => testPhones.has(phone);
  return {
    allowsRecipient,
    send(phone, message) {
      if (!allowsRecipient(phone)) {
        return Promise.reject(new Error("SMS_TEST_RECIPIENT_NOT_ALLOWED"));
      }
      writeLog(
        JSON.stringify({
          event: "local_sms_fixture",
          recipient: `+20********${phone.slice(-2)}`,
          message,
        }),
      );
      return Promise.resolve();
    },
  };
}
