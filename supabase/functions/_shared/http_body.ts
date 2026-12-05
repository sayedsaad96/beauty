import { CommandError } from "./errors.ts";

const MAX_JSON_BYTES = 64 * 1024;

export async function readJsonText(request: Request): Promise<string> {
  const contentType = request.headers.get("content-type")?.split(";", 1)[0]
    .trim().toLowerCase();
  if (contentType !== "application/json" || !request.body) {
    throw new CommandError("VALIDATION_ERROR", "INVALID_COMMAND_JSON");
  }
  const reader = request.body.getReader();
  const decoder = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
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
    return body + decoder.decode();
  } catch (error) {
    await reader.cancel().catch(() => {});
    if (error instanceof CommandError) throw error;
    throw new CommandError("VALIDATION_ERROR", "INVALID_COMMAND_JSON");
  } finally {
    reader.releaseLock();
  }
}
