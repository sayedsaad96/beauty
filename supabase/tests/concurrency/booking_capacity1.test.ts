import { capacityRace, enabled } from "./_harness.ts";

Deno.test({
  name: "AT-10 capacity-one-confirmation-race",
  ignore: !enabled,
  fn: () => capacityRace(1, [0, 0]),
});
