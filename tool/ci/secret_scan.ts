import { fail, files } from "./guard_utils.ts";

const privateKeyHeader = "-----BEGIN PRIVATE KEY-----";
const secretPrefix = "sb_secret_";
const credentialPatterns = [
  // Dart kernel string tables can concatenate an SDK prefix and another label.
  new RegExp(`${secretPrefix}[A-Za-z0-9_-]{20,}`, "i"),
  new RegExp(`${privateKeyHeader}(?:\\s|\\\\[rn])+[A-Za-z0-9+/=]{20,}`),
  new RegExp(["EDGE", "COMMAND", "DB", "URL="].join("_"), "i"),
  /postgres(?:ql)?:\/\/edge_command(?:\.[a-z0-9]+)?:[^@\s"'`]+@/i,
  /eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}/,
];
const sourcePatterns = [
  ...credentialPatterns,
  /service_role/i,
  new RegExp(secretPrefix, "i"),
  new RegExp(privateKeyHeader),
];
const decoder = new TextDecoder();
const findings: string[] = [];
function safePath(path: string): string {
  return sourcePatterns.some((pattern) => pattern.test(path))
    ? "[redacted path]"
    : path;
}
function scan(bytes: Uint8Array, location: string, patterns = sourcePatterns) {
  const chunkSize = 1024 * 1024;
  const overlap = 16384;
  for (let start = 0; start < bytes.length; start += chunkSize) {
    const chunk = decoder.decode(
      bytes.subarray(start, start + chunkSize + overlap),
    );
    if (patterns.some((pattern) => pattern.test(chunk))) {
      findings.push(`Potential secret found in ${safePath(location)}`);
      return;
    }
  }
}

// APK and AAB files are ZIP archives; inspect decompressed entries as well as
// the archive bytes. Reject unsupported or malformed archives rather than pass.
async function scanZip(bytes: Uint8Array, path: string) {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let end = -1;
  for (let i = bytes.length - 22; i >= Math.max(0, bytes.length - 65557); i--) {
    if (
      view.getUint32(i, true) === 0x06054b50 &&
      i + 22 + view.getUint16(i + 20, true) === bytes.length
    ) {
      end = i;
      break;
    }
  }
  if (end < 0) throw new Error("missing ZIP directory");
  const count = view.getUint16(end + 10, true);
  let pos = view.getUint32(end + 16, true);
  if (
    count === 0xffff || pos === 0xffffffff ||
    view.getUint16(end + 4, true) !== 0 || view.getUint16(end + 6, true) !== 0
  ) throw new Error("unsupported ZIP format");
  for (let n = 0; n < count; n++) {
    if (pos + 46 > end || view.getUint32(pos, true) !== 0x02014b50) {
      throw new Error("invalid ZIP directory");
    }
    const flags = view.getUint16(pos + 8, true);
    const method = view.getUint16(pos + 10, true);
    const size = view.getUint32(pos + 20, true);
    const unpacked = view.getUint32(pos + 24, true);
    const nameLength = view.getUint16(pos + 28, true);
    const extraLength = view.getUint16(pos + 30, true);
    const commentLength = view.getUint16(pos + 32, true);
    const offset = view.getUint32(pos + 42, true);
    const next = pos + 46 + nameLength + extraLength + commentLength;
    if (
      flags & 1 || size === 0xffffffff || unpacked === 0xffffffff ||
      next > end || offset + 30 > bytes.length ||
      view.getUint32(offset, true) !== 0x04034b50
    ) throw new Error("unsupported ZIP entry");
    const start = offset + 30 + view.getUint16(offset + 26, true) +
      view.getUint16(offset + 28, true);
    if (start + size > bytes.length || unpacked > 256 * 1024 * 1024) {
      throw new Error("invalid or oversized ZIP entry");
    }
    const compressed = bytes.subarray(start, start + size);
    let content: Uint8Array;
    if (method === 0) content = compressed;
    else if (method === 8) {
      const stream = new Blob([compressed]).stream().pipeThrough(
        new DecompressionStream("deflate-raw"),
      );
      const chunks: Uint8Array[] = [];
      let total = 0;
      for await (const chunk of stream) {
        total += chunk.length;
        if (total > unpacked) {
          throw new Error("ZIP entry exceeds declared size");
        }
        chunks.push(chunk);
      }
      content = new Uint8Array(total);
      let at = 0;
      for (const chunk of chunks) {
        content.set(chunk, at);
        at += chunk.length;
      }
    } else throw new Error("unsupported ZIP compression");
    if (content.length !== unpacked) throw new Error("invalid ZIP entry size");
    const location = `${path} (archive entry ${n + 1})`;
    const nameBytes = bytes.subarray(pos + 46, pos + 46 + nameLength);
    const name = decoder.decode(nameBytes);
    scan(nameBytes, location);
    // The Flutter kernel, AOT image, and symbols include SDK key-parser labels
    // even when the app carries no keys. They still require a key scan.
    const compiledFlutter =
      /^(?:base\/)?assets\/flutter_assets\/kernel_blob\.bin$/
        .test(name) ||
      /^(?:base\/)?lib\/[^/]+\/libapp\.so$/.test(name) ||
      /^BUNDLE-METADATA\/com\.android\.tools\.build\.debugsymbols\/[^/]+\/libapp\.so\.(?:sym|dbg)$/
        .test(
          name,
        );
    scan(
      content,
      location,
      compiledFlutter ? credentialPatterns : sourcePatterns,
    );
    pos = next;
  }
}
for (
  const root of [
    "lib",
    "admin/src",
    "android",
    "env",
    "build/app/outputs",
    "admin/dist",
  ]
) {
  for await (const path of files(root)) {
    const bytes = await Deno.readFile(path);
    if (/\.(apk|aab)$/i.test(path)) {
      scan(bytes, path, credentialPatterns);
      try {
        await scanZip(bytes, path);
      } catch {
        findings.push(`Could not safely inspect archive ${safePath(path)}`);
      }
    } else {
      // Compiled Vite JS bundles include @supabase/supabase-js key-prefix parser
      // labels (e.g. startsWith('sb_secret_')); still scan strictly for credentials.
      const compiledAdminJs = /^admin\/dist\/assets\/.*\.js$/i.test(path);
      scan(bytes, path, compiledAdminJs ? credentialPatterns : sourcePatterns);
    }
  }
}
fail(findings);
