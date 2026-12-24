import { deepEqual, equal, rejects, throws } from "node:assert/strict";
import {
  type AttributionClaims,
  createAttributionSigner,
} from "../attribution.ts";

const brand = "21000000-0000-4000-8000-000000000001";
const link = "21000000-0000-4000-8000-000000000002";
const key = "13".repeat(32);

Deno.test("attribution verifies the brand, lifetime and exact signed bytes", async () => {
  const signer = createAttributionSigner(key);
  const claims: AttributionClaims = {
    brand_id: brand,
    kind: "SHARE_LINK",
    share_link_id: link,
    issued_at: 100,
    expires_at: 200,
  };
  const token = await signer.issue(claims);
  deepEqual(await signer.verify(token, brand, 100), claims);
  equal(await signer.verify(token, brand, 99), null);
  equal(await signer.verify(token, brand, 200), null);
  equal(await signer.verify(token, link, 150), null);
  equal(await signer.verify(undefined, brand, 150), null);
  equal(
    await createAttributionSigner("14".repeat(32)).verify(token, brand, 150),
    null,
  );

  const [version, payload, signature] = token.split(".");
  const replacement = payload[0] === "A" ? "B" : "A";
  equal(
    await signer.verify(
      `${version}.${replacement}${payload.slice(1)}.${signature}`,
      brand,
      150,
    ),
    null,
  );
  equal(await signer.verify(`${token}=`, brand, 150), null);
});

Deno.test("attribution validates source-specific fields", async () => {
  throws(() => createAttributionSigner("short"));
  const signer = createAttributionSigner(key);
  const base = { brand_id: brand, issued_at: 100, expires_at: 200 };
  await rejects(() => signer.issue({ ...base, kind: "SHARE_LINK" }));
  await rejects(() =>
    signer.issue({ ...base, kind: "DISCOVERY", share_link_id: link })
  );
  const claims = { ...base, kind: "DISCOVERY" } as const;
  deepEqual(
    await signer.verify(await signer.issue(claims), brand, 199),
    claims,
  );
});
