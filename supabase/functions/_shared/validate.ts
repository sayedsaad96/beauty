import { Ajv2020, type ValidateFunction } from "npm:ajv@8.20.0/dist/2020.js";
import requestEnvelope from "../../../contracts/schemas/envelope.request.json" with {
  type: "json",
};
import responseEnvelope from "../../../contracts/schemas/envelope.response.json" with {
  type: "json",
};
import errorSchema from "../../../contracts/schemas/error.json" with {
  type: "json",
};
import type {
  CommandFailure,
  CommandRequest,
  CommandSuccess,
} from "./envelope.ts";
import { CommandError, type ErrorCode } from "./errors.ts";

export type RequestBody = CommandRequest<Record<string, unknown>>;
export type CommandResponse = CommandSuccess | CommandFailure;
export type RequestValidator = ValidateFunction<RequestBody>;

const validator = new Ajv2020({ strict: true });
validator.addSchema([requestEnvelope, responseEnvelope, errorSchema]);
const responseValidator = validator.compile<CommandResponse>({
  $ref: responseEnvelope.$id,
});
const codes = new Set<string>(errorSchema.properties.code.enum);

export function isErrorCode(value: unknown): value is ErrorCode {
  return typeof value === "string" && codes.has(value);
}

export function compileRequest(schema: object): RequestValidator {
  return validator.compile<RequestBody>(schema);
}

export function validateResponse(value: unknown): CommandResponse {
  if (!responseValidator(value)) {
    throw new Error("Invalid command response envelope");
  }
  return value;
}

const MAX_JSON_BYTES = 64 * 1024;

export async function readCommandJson(request: Request): Promise<unknown> {
  const contentType = request.headers.get("content-type")?.split(";", 1)[0]
    .trim().toLowerCase();
  if (contentType !== "application/json" || !request.body) {
    throw new CommandError("VALIDATION_ERROR", "INVALID_COMMAND_JSON");
  }
  const reader = request.body.getReader();
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let size = 0;
  let body = "";
  try {
    for (
      let chunk = await reader.read();
      !chunk.done;
      chunk = await reader.read()
    ) {
      size += chunk.value.byteLength;
      if (size > MAX_JSON_BYTES) {
        throw new CommandError(
          "VALIDATION_ERROR",
          "COMMAND_BODY_TOO_LARGE",
          413,
        );
      }
      body += decoder.decode(chunk.value, { stream: true });
    }
    return JSON.parse(body + decoder.decode());
  } catch (error) {
    await reader.cancel().catch(() => {});
    if (error instanceof CommandError) throw error;
    throw new CommandError("VALIDATION_ERROR", "INVALID_COMMAND_JSON");
  } finally {
    reader.releaseLock();
  }
}
