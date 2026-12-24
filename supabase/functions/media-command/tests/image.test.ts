import { inspectImage, sha256Hex } from "../image.ts";
function rejects(fn: () => unknown) {
  try {
    fn();
  } catch {
    return;
  }
  throw new Error("Expected rejection");
}
const jpeg = new Uint8Array([
  0xff,
  0xd8,
  0xff,
  0xc0,
  0,
  8,
  8,
  0,
  2,
  0,
  3,
  1,
  0xff,
  0xda,
  0,
  2,
  1,
  2,
  0xff,
  0xd9,
]);
Deno.test("validates JPEG dimensions, expected MIME and image completion", async () => {
  const info = inspectImage(jpeg, "image/jpeg");
  if (info.width !== 3 || info.height !== 2) {
    throw new Error("Wrong dimensions");
  }
  rejects(() => inspectImage(jpeg, "image/webp"));
  rejects(() => inspectImage(jpeg.subarray(0, jpeg.length - 1), "image/jpeg"));
  rejects(() => inspectImage(jpeg, "image/jpeg", 1));
  if ((await sha256Hex(jpeg)).length !== 64) throw new Error("Wrong hash");
});
Deno.test("refuses EXIF/GPS and PNG renamed JPEG", () => {
  const tagged = new Uint8Array([
    ...jpeg.subarray(0, 2),
    0xff,
    0xe1,
    0,
    10,
    69,
    120,
    105,
    102,
    0,
    0,
    71,
    80,
    ...jpeg.subarray(2),
  ]);
  rejects(() => inspectImage(tagged, "image/jpeg"));
  rejects(() =>
    inspectImage(
      new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0, 0, 0, 0, 0]),
      "image/jpeg",
    )
  );
});
Deno.test("refuses WebP metadata chunk", () => {
  const b = new Uint8Array([
    82,
    73,
    70,
    70,
    26,
    0,
    0,
    0,
    87,
    69,
    66,
    80,
    86,
    80,
    56,
    76,
    5,
    0,
    0,
    0,
    47,
    0,
    0,
    0,
    0,
    0,
    69,
    88,
    73,
    70,
    0,
    0,
    0,
    0,
  ]);
  rejects(() => inspectImage(b, "image/webp"));
});
