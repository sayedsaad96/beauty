import { capacityRace, enabled } from "./_harness.ts";

Deno.test({
  name: "AT-11 partial-overlap-capacity-race",
  ignore: !enabled,
  fn: () => capacityRace(2, [0, 15, 30]),
});
