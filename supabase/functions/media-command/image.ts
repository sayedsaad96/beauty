export interface ImageInfo {
  mime: "image/jpeg" | "image/webp";
  width: number;
  height: number;
}
const text = (b: Uint8Array, start: number, n: number) =>
  String.fromCharCode(...b.subarray(start, start + n));
const u16 = (b: Uint8Array, n: number) => b[n] * 256 + b[n + 1];
const le24 = (b: Uint8Array, n: number) =>
  b[n] + b[n + 1] * 256 + b[n + 2] * 65536;
const le32 = (b: Uint8Array, n: number) =>
  (b[n] + b[n + 1] * 256 + b[n + 2] * 65536 + b[n + 3] * 16777216) >>> 0;
function invalid(): never {
  throw new Error("INVALID_IMAGE");
}
function checked(
  mime: ImageInfo["mime"],
  width: number,
  height: number,
  limit: number,
): ImageInfo {
  if (!width || !height || width > limit || height > limit) invalid();
  return { mime, width, height };
}
/** Inspects the entire encoded file; metadata is refused, never retained. */
export function inspectImage(
  b: Uint8Array,
  expectedMime: string,
  limit = 2048,
): ImageInfo {
  if (b.length < 16 || !Number.isInteger(limit) || limit < 1) invalid();
  if (b[0] === 0xff && b[1] === 0xd8) {
    if (expectedMime !== "image/jpeg") invalid();
    let i = 2, width = 0, height = 0, scan = false, ended = false;
    while (i < b.length) {
      if (b[i++] !== 0xff) invalid();
      while (i < b.length && b[i] === 0xff) i++;
      if (i >= b.length) invalid();
      const marker = b[i++];
      if (marker === 0xd9) {
        ended = true;
        break;
      }
      if (
        marker === 0x00 || marker === 0xd8 || (marker >= 0xd0 && marker <= 0xd7)
      ) invalid();
      if (i + 2 > b.length) invalid();
      const len = u16(b, i);
      if (len < 2 || i + len > b.length) invalid();
      // APP1 can carry EXIF/GPS or XMP; APP13 can carry IPTC metadata.
      if (marker === 0xe1 || marker === 0xed || marker === 0xfe) invalid();
      if (
        [
          0xc0,
          0xc1,
          0xc2,
          0xc3,
          0xc5,
          0xc6,
          0xc7,
          0xc9,
          0xca,
          0xcb,
          0xcd,
          0xce,
          0xcf,
        ].includes(marker)
      ) {
        if (len < 8 || width || height) invalid();
        height = u16(b, i + 3);
        width = u16(b, i + 5);
      }
      i += len;
      if (marker === 0xda) {
        scan = true;
        while (i < b.length) {
          if (b[i++] !== 0xff) continue;
          while (i < b.length && b[i] === 0xff) i++;
          if (i >= b.length) invalid();
          if (b[i] === 0x00 || (b[i] >= 0xd0 && b[i] <= 0xd7)) {
            i++;
            continue;
          }
          i--;
          break;
        }
      }
    }
    if (!scan || !ended || i !== b.length) invalid();
    return checked("image/jpeg", width, height, limit);
  }
  if (
    text(b, 0, 4) !== "RIFF" || text(b, 8, 4) !== "WEBP" ||
    expectedMime !== "image/webp" || le32(b, 4) + 8 !== b.length
  ) invalid();
  let i = 12,
    width = 0,
    height = 0,
    images = 0,
    canvasWidth = 0,
    canvasHeight = 0;
  while (i + 8 <= b.length) {
    const kind = text(b, i, 4),
      len = le32(b, i + 4),
      start = i + 8,
      end = start + len;
    if (end > b.length || end + (len % 2) > b.length) invalid();
    if (
      kind === "EXIF" || kind === "XMP " || kind === "ANIM" || kind === "ANMF"
    ) invalid();
    if (kind === "VP8X") {
      if (len !== 10 || (b[start] & 0x0e) !== 0 || canvasWidth) invalid();
      canvasWidth = le24(b, start + 4) + 1;
      canvasHeight = le24(b, start + 7) + 1;
    } else if (kind === "VP8 ") {
      if (
        len < 10 || b[start + 3] !== 0x9d || b[start + 4] !== 0x01 ||
        b[start + 5] !== 0x2a
      ) invalid();
      width = (b[start + 6] + b[start + 7] * 256) & 0x3fff;
      height = (b[start + 8] + b[start + 9] * 256) & 0x3fff;
      images++;
    } else if (kind === "VP8L") {
      if (len < 5 || b[start] !== 0x2f) invalid();
      const bits = le32(b, start + 1);
      width = (bits & 0x3fff) + 1;
      height = ((bits >>> 14) & 0x3fff) + 1;
      images++;
    }
    i = end + (len % 2);
  }
  if (
    i !== b.length || images !== 1 ||
    (canvasWidth && (canvasWidth !== width || canvasHeight !== height))
  ) invalid();
  return checked("image/webp", width, height, limit);
}
export async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const hash = await crypto.subtle.digest(
    "SHA-256",
    Uint8Array.from(bytes).buffer,
  );
  return Array.from(
    new Uint8Array(hash),
    (n) => n.toString(16).padStart(2, "0"),
  ).join("");
}
