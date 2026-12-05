import { CommandError } from "./errors.ts";

export async function requireEnabled(
  readEnabled: () => Promise<boolean>,
): Promise<void> {
  if (await readEnabled() !== true) {
    throw new CommandError("FEATURE_DISABLED", "COMMAND_FEATURE_DISABLED");
  }
}
