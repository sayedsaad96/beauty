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
import collaborationTerms from "../../../contracts/schemas/collaboration-terms.json" with {
  type: "json",
};
import type {
  CommandFailure,
  CommandRequest,
  CommandSuccess,
} from "./envelope.ts";
import { CommandError, type ErrorCode } from "./errors.ts";
import { readJsonText } from "./http_body.ts";

export type RequestBody = CommandRequest<Record<string, unknown>>;
export type CommandResponse = CommandSuccess | CommandFailure;
export type RequestValidator = ValidateFunction<RequestBody>;

const validator = new Ajv2020({ strict: true });
validator.addSchema([
  requestEnvelope,
  responseEnvelope,
  errorSchema,
  collaborationTerms,
]);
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

export async function readCommandJson(request: Request): Promise<unknown> {
  const body = await readJsonText(request);
  try {
    return JSON.parse(body.replace(/^\uFEFF/, ""));
  } catch {
    throw new CommandError("VALIDATION_ERROR", "INVALID_COMMAND_JSON");
  }
}
