import {
  type CommandDependencies,
  type CommandRoute,
  createCommandHandler,
} from "../_shared/command.ts";

// Populate the map from this function's handlers and start it with Deno.serve.
export function createHandler(dependencies: CommandDependencies) {
  return createCommandHandler(new Map<string, CommandRoute>(), dependencies);
}
