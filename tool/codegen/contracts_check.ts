import { Ajv2020 } from "npm:ajv@8.20.0/dist/2020.js";

type Schema = Record<string, unknown>;
const requestId = "https://beauty.invalid/contracts/envelope.request.json";
const responseId = "https://beauty.invalid/contracts/envelope.response.json";
const shared = new Set([
  "envelope.request.json",
  "envelope.response.json",
  "error.json",
  "enums.json",
  "collaboration-terms.json",
]);
const defaultRoot = new URL("../../", import.meta.url);

async function files(dir: URL): Promise<URL[]> {
  const result: URL[] = [];
  try {
    for await (const entry of Deno.readDir(dir)) {
      const url = new URL(
        encodeURIComponent(entry.name) + (entry.isDirectory ? "/" : ""),
        dir,
      );
      if (entry.isDirectory) result.push(...await files(url));
      else if (entry.isFile && entry.name.endsWith(".json")) result.push(url);
    }
  } catch (error) {
    if (!(error instanceof Deno.errors.NotFound)) throw error;
  }
  return result.sort((a, b) => a.href.localeCompare(b.href));
}

function dictionaryEnums(markdown: string): Record<string, string[]> {
  const section = markdown.match(/## 1\. Enums\s*([\s\S]*?)\n## 2\./)?.[1];
  if (!section) throw new Error("Missing dictionary enum section");
  const result: Record<string, string[]> = {};
  let rows = 0;
  for (const line of section.split(/\r?\n/)) {
    if (!line.startsWith("|") || /^\|\s*(Enum|---)/.test(line)) continue;
    rows++;
    const cells = line.split("|");
    const name = cells[1]?.match(/^\s*`([a-z][a-z0-9_]*)`(?:\s|\(|$)/)?.[1];
    if (!name || !cells[2] || Object.hasOwn(result, name)) {
      throw new Error(`Malformed enum row: ${line}`);
    }
    const valuesCell = cells[2].replace(/\(P1 adds ([^)]*)\)/g, "; $1").replace(
      /\([^)]*\)/g,
      (annotation) => {
        if (
          annotation.includes("`") &&
          !/^\(nullable; required iff `MANUAL_EXTERNAL`\)$/.test(annotation) &&
          !/^\(`EXPIRING_SOON` is derived for UI\)$/.test(annotation)
        ) {
          throw new Error(`Unrecognized enum annotation: ${line}`);
        }
        return "";
      },
    );
    const values = [...valuesCell.matchAll(/`([^`]+)`/g)].map((match) =>
      match[1]
    );
    const remainder = valuesCell.replace(/`[^`]+`/g, "").replace(/[,;\s]/g, "")
      .replace(/P1:/g, "");
    if (
      !values.length || values.some((value) =>
        !/^[A-Z][A-Z0-9_]*$/.test(value)
      ) || new Set(values).size !== values.length || remainder
    ) throw new Error(`Malformed enum values: ${line}`);
    result[name] = values;
  }
  if (!rows) throw new Error("No enum rows found");
  return result;
}

function isRecord(value: unknown): value is Schema {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function referencesEnvelope(schema: Schema, expected: string): boolean {
  const schemaId = schema.$id;
  if (typeof schemaId !== "string") return false;
  const references = [
    schema,
    ...(Array.isArray(schema.allOf) ? schema.allOf.filter(isRecord) : []),
  ];
  return references.some((part) => {
    if (typeof part.$ref !== "string") return false;
    try {
      const referenceBase = typeof part.$id === "string"
        ? new URL(part.$id, schemaId)
        : schemaId;
      return new URL(part.$ref, referenceBase).href === expected;
    } catch {
      return false;
    }
  });
}

export async function checkContracts(root = defaultRoot): Promise<void> {
  const schemasRoot = new URL("contracts/schemas/", root);
  const schemaFiles = [
    ...await files(schemasRoot),
    ...await files(new URL("contracts/commands/", root)),
  ];
  const ajv = new Ajv2020({ strict: true, allErrors: true });
  const schemas = new Map<string, Schema>();
  for (const url of schemaFiles) {
    const name = decodeURIComponent(url.pathname.split("/").pop()!);
    if (schemas.has(name)) {
      throw new Error(`Duplicate schema filename: ${name}`);
    }
    const schema: unknown = JSON.parse(await Deno.readTextFile(url));
    if (
      !isRecord(schema) || typeof schema.$id !== "string" ||
      schema.$schema !== "https://json-schema.org/draft/2020-12/schema"
    ) throw new Error(`Invalid schema metadata: ${name}`);
    try {
      new URL(schema.$id as string);
    } catch {
      throw new Error(`Schema must have an absolute $id: ${name}`);
    }
    if (
      url.href.startsWith(schemasRoot.href) &&
      schema.$id !== `https://beauty.invalid/contracts/${name}`
    ) {
      throw new Error(`Incorrect shared schema $id: ${name}`);
    }
    const isSharedFile = url.href.startsWith(schemasRoot.href);
    if (isSharedFile !== shared.has(name)) {
      throw new Error(`Schema in wrong directory: ${name}`);
    }
    if (!isSharedFile) {
      const kind = name.endsWith(".request.json")
        ? "request"
        : name.endsWith(".response.json")
        ? "response"
        : null;
      if (
        !kind ||
        !referencesEnvelope(schema, kind === "request" ? requestId : responseId)
      ) {
        throw new Error(
          `Command schema ${name} must directly reference its ${
            kind ?? "matching"
          } envelope`,
        );
      }
    }
    schemas.set(name, schema);
    ajv.addSchema(schema);
  }
  for (const name of shared) {
    if (!schemas.has(name)) throw new Error(`Missing shared schema: ${name}`);
  }
  for (const [name, schema] of schemas) {
    if (!ajv.getSchema(schema.$id as string)) {
      throw new Error(`Failed to compile ${name}`);
    }
  }
  const dictionary = dictionaryEnums(
    await Deno.readTextFile(
      new URL("docs/architecture/data-dictionary.md", root),
    ),
  );
  const defs = schemas.get("enums.json")!.$defs;
  if (!isRecord(defs)) throw new Error("Missing enum definitions");
  const actual: Record<string, unknown> = {};
  for (const [name, value] of Object.entries(defs)) {
    if (
      !isRecord(value) || value.type !== "string" || !Array.isArray(value.enum)
    ) throw new Error(`Malformed enum schema: ${name}`);
    actual[name] = value.enum;
  }
  const expectedNames = Object.keys(dictionary);
  const actualNames = Object.keys(actual);
  for (
    let index = 0;
    index < Math.max(expectedNames.length, actualNames.length);
    index++
  ) {
    const expectedName = expectedNames[index];
    const actualName = actualNames[index];
    if (expectedName !== actualName) {
      throw new Error(
        `Enum order or name differs at ${index}: expected ${
          expectedName ?? "<none>"
        }, got ${actualName ?? "<none>"}`,
      );
    }
    if (
      JSON.stringify(dictionary[expectedName]) !==
        JSON.stringify(actual[expectedName])
    ) {
      throw new Error(`Enum values differ for ${expectedName}`);
    }
  }
  const fixturesRoot = new URL("contracts/fixtures/", root);
  for (const url of await files(fixturesRoot)) {
    const relative = decodeURIComponent(
      url.href.slice(fixturesRoot.href.length),
    );
    const parts = relative.split("/");
    const fixtureName = parts.at(-1)!;
    const match = fixtureName.match(/^(.*)\.(request|response)\.json$/);
    if (!match) throw new Error(`Unknown fixture filename: ${relative}`);
    const command = parts.length === 1 ? match[1] : parts[0];
    if (
      !/^[a-z][a-zA-Z0-9_-]*(?:\.[a-zA-Z0-9_-]+)*(?:\.v[0-9]+)?$/.test(command)
    ) throw new Error(`Invalid fixture command: ${relative}`);
    const name = `${command}.${match[2]}.json`;
    const schema = schemas.get(name);
    if (!schema || shared.has(name)) {
      throw new Error(`Missing command schema ${name} for fixture ${relative}`);
    }
    const validate = ajv.getSchema(schema.$id as string)!;
    if (!validate(JSON.parse(await Deno.readTextFile(url)))) {
      throw new Error(
        `Invalid fixture ${relative}: ${ajv.errorsText(validate.errors)}`,
      );
    }
  }
}

if (import.meta.main) {
  try {
    await checkContracts();
    console.log("Contracts and dictionary enums are valid.");
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    Deno.exit(1);
  }
}
