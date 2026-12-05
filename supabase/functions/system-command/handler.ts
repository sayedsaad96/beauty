import {
  type CommandDependencies,
  createCommandHandler,
} from "../_shared/command.ts";
import { systemPingRoute } from "./handlers/system.ping.ts";

export function createSystemCommandHandler(dependencies: CommandDependencies) {
  return createCommandHandler(
    new Map([["system.ping", systemPingRoute]]),
    dependencies,
  );
}
