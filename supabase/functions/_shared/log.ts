import { isRequestId } from "./request_id.ts";

const sensitiveKeys = new Set([
  "phone",
  "phonenumber",
  "phonee164",
  "contactphone",
  "contactphonee164",
  "mobile",
  "mobilenumber",
  "address",
  "addresstext",
  "addressnotes",
  "homeaddress",
  "streetaddress",
  "dob",
  "dateofbirth",
  "birthdate",
  "selfie",
  "selfieurl",
  "selfieimage",
  "name",
  "username",
  "firstname",
  "lastname",
  "fullname",
  "displayname",
  "legalname",
  "face",
  "faceurl",
  "faceimage",
  "facephoto",
  "facedata",
  "token",
  "accesstoken",
  "refreshtoken",
  "authtoken",
  "idtoken",
  "bearertoken",
  "authorization",
  "auth",
  "apikey",
  "xapikey",
  "password",
  "secret",
  "clientsecret",
]);
const numberSequence =
  /(?<![\d٠-٩۰-۹])\+?[\d٠-٩۰-۹]+(?:[ ()-]{1,3}[\d٠-٩۰-۹]+)*/g;

function maskNumbers(text: string): string {
  return text.replace(numberSequence, (match) => {
    const normalized = match.replace(/[٠-٩۰-۹]/g, (digit) => {
      const point = digit.codePointAt(0)!;
      return String(point >= 0x6f0 ? point - 0x6f0 : point - 0x660);
    });
    const digits = normalized.replace(/\D/g, "");
    if (digits.length < 10) return match;
    const prefix = digits.startsWith("20") && normalized.startsWith("+")
      ? "+20"
      : "";
    return prefix + "*".repeat(digits.length - (prefix ? 4 : 2)) +
      digits.slice(-2);
  });
}

export function sanitizeLog(value: unknown): unknown {
  const active = new WeakSet<object>();
  function sanitize(input: unknown): unknown {
    if (typeof input === "string") return maskNumbers(input);
    if (typeof input === "bigint") return maskNumbers(String(input));
    if (input === null || typeof input !== "object") return input;
    if (active.has(input)) return "[Circular]";
    active.add(input);
    const output = Array.isArray(input)
      ? input.map(sanitize)
      : Object.fromEntries(
        Object.entries(input).flatMap(([key, item]) => {
          const alias = key.replace(/[^a-z0-9]/gi, "").toLowerCase();
          if (sensitiveKeys.has(alias)) return [];
          const output = alias === "requestid" && isRequestId(item)
            ? item
            : sanitize(item);
          return [[key, output] as const];
        }),
      );
    active.delete(input);
    return output;
  }
  return sanitize(value);
}

export function log(fields: Record<string, unknown>): void {
  console.log(JSON.stringify(sanitizeLog(fields)));
}
