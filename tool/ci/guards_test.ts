const guardDir = import.meta.dirname!;
async function runGuard(
  cwd: string,
  script: string,
): Promise<Deno.CommandOutput> {
  return await new Deno.Command(Deno.execPath(), {
    args: ["run", "--allow-read", `${guardDir}/${script}`],
    cwd,
    stdout: "piped",
    stderr: "piped",
  }).output();
}
function assert(value: unknown, message: string): asserts value {
  if (!value) throw new Error(message);
}
async function fixture(fn: (dir: string) => Promise<void>) {
  const dir = await Deno.makeTempDir();
  try {
    await fn(dir);
  } finally {
    await Deno.remove(dir, { recursive: true });
  }
}
Deno.test("commerce routes, path components and SQL keywords", () =>
  fixture(async (dir) => {
    await Deno.mkdir(`${dir}/admin/src`, { recursive: true });
    await Deno.mkdir(`${dir}/supabase/migrations`, { recursive: true });
    await Deno.writeTextFile(
      `${dir}/supabase/migrations/test.sql`,
      "select id from items order by id;",
    );
    assert(
      (await runGuard(dir, "commerce_guard.ts")).success,
      "ORDER BY should pass",
    );
    await Deno.writeTextFile(
      `${dir}/admin/src/routes.ts`,
      "const route = { path: 'cart' };",
    );
    assert(
      !(await runGuard(dir, "commerce_guard.ts")).success,
      "relative route must fail",
    );
    await Deno.remove(`${dir}/admin/src/routes.ts`);
    await Deno.mkdir(`${dir}/lib/features/cart`, { recursive: true });
    await Deno.writeTextFile(`${dir}/lib/features/cart/index.dart`, "");
    assert(
      !(await runGuard(dir, "commerce_guard.ts")).success,
      "entity directory must fail",
    );
  }));
async function compressedZip(nameText: string, payloadText: string) {
  const payload = new TextEncoder().encode(payloadText);
  const compressed = new Uint8Array(
    await new Response(
      new Blob([payload]).stream().pipeThrough(
        new CompressionStream("deflate-raw"),
      ),
    ).arrayBuffer(),
  );
  const name = new TextEncoder().encode(nameText);
  const zip = new Uint8Array(
    30 + name.length + compressed.length + 46 + name.length + 22,
  );
  const view = new DataView(zip.buffer);
  const central = 30 + name.length + compressed.length;
  const end = central + 46 + name.length;
  view.setUint32(0, 0x04034b50, true);
  view.setUint16(8, 8, true);
  view.setUint32(18, compressed.length, true);
  view.setUint32(22, payload.length, true);
  view.setUint16(26, name.length, true);
  zip.set(name, 30);
  zip.set(compressed, 30 + name.length);
  view.setUint32(central, 0x02014b50, true);
  view.setUint16(central + 10, 8, true);
  view.setUint32(central + 20, compressed.length, true);
  view.setUint32(central + 24, payload.length, true);
  view.setUint16(central + 28, name.length, true);
  zip.set(name, central + 46);
  view.setUint32(end, 0x06054b50, true);
  view.setUint16(end + 8, 1, true);
  view.setUint16(end + 10, 1, true);
  view.setUint32(end + 12, 46 + name.length, true);
  view.setUint32(end + 16, central, true);
  return zip;
}
Deno.test("secret scan inspects compressed APK entries", () =>
  fixture(async (dir) => {
    await Deno.mkdir(`${dir}/build/app/outputs`, { recursive: true });
    await Deno.writeFile(
      `${dir}/build/app/outputs/test.apk`,
      await compressedZip("payload", ["service", "role"].join("_")),
    );
    const result = await runGuard(dir, "secret_scan.ts");
    assert(!result.success, "compressed marker must fail");
    assert(
      new TextDecoder().decode(result.stderr).includes("archive entry"),
      "archive finding expected",
    );
  }));
Deno.test("AT-57: Edge database login is rejected in client source and APK entries", () =>
  fixture(async (dir) => {
    const syntheticUri =
      "postgres://edge_command.example:fixture@database.example:6543/postgres";
    await Deno.mkdir(`${dir}/admin/src`, { recursive: true });
    await Deno.writeTextFile(
      `${dir}/admin/src/test.ts`,
      `export const url = '${syntheticUri}';`,
    );
    const sourceResult = await runGuard(dir, "secret_scan.ts");
    assert(
      !sourceResult.success,
      "client source containing the Edge login must fail",
    );
    await Deno.writeTextFile(
      `${dir}/admin/src/test.ts`,
      "export const url = 'https://example.invalid';",
    );
    await Deno.mkdir(`${dir}/build/app/outputs`, { recursive: true });
    await Deno.writeFile(
      `${dir}/build/app/outputs/test.apk`,
      await compressedZip("assets/test", syntheticUri),
    );
    const artifactResult = await runGuard(dir, "secret_scan.ts");
    assert(
      !artifactResult.success,
      "an APK containing the Edge login must fail",
    );
    assert(
      !new TextDecoder().decode(artifactResult.stderr).includes(syntheticUri),
      "findings must omit the credential",
    );
  }));
Deno.test("compiled Flutter entries distinguish SDK labels from key material", () =>
  fixture(async (dir) => {
    const output = `${dir}/build/app/outputs`;
    await Deno.mkdir(output, { recursive: true });
    const name = "assets/flutter_assets/kernel_blob.bin";
    const prefix = ["sb", "secret", ""].join("_");
    const label = ["service", "role"].join("_");
    const header = ["-----BEGIN", "PRIVATE KEY-----"].join(" ");
    const literals = `${label}\0${prefix}inLegacyMode ${header}\0`;
    await Deno.writeFile(
      `${output}/test.apk`,
      await compressedZip(name, literals),
    );
    const symbols =
      "BUNDLE-METADATA/com.android.tools.build.debugsymbols/arm64-v8a/libapp.so.sym";
    await Deno.writeFile(
      `${output}/test.aab`,
      await compressedZip(symbols, literals),
    );
    assert(
      (await runGuard(dir, "secret_scan.ts")).success,
      "SDK labels should pass",
    );
    await Deno.writeFile(
      `${output}/test.aab`,
      await compressedZip(
        symbols,
        `${literals}${prefix}synthetic_ci_credential_0000`,
      ),
    );
    const result = await runGuard(dir, "secret_scan.ts");
    assert(!result.success, "compiled credential must fail");
    assert(
      !new TextDecoder().decode(result.stderr).includes(
        "synthetic_ci_credential",
      ),
      "do not log matched values",
    );
  }));
Deno.test("raw styles and secret markers fail and clean source passes", () =>
  fixture(async (dir) => {
    await Deno.mkdir(`${dir}/lib`, { recursive: true });
    await Deno.writeTextFile(
      `${dir}/lib/test.dart`,
      `const value = "${["service", "role"].join("_")}";`,
    );
    assert(
      !(await runGuard(dir, "secret_scan.ts")).success,
      "secret marker must fail",
    );
    await Deno.writeTextFile(
      `${dir}/lib/test.dart`,
      "final color = Color(0xFFFFFFFF);",
    );
    assert(
      !(await runGuard(dir, "check_raw_styles.ts")).success,
      "raw color must fail",
    );
    await Deno.writeTextFile(`${dir}/lib/test.dart`, "void main() {}");
    assert(
      (await runGuard(dir, "secret_scan.ts")).success,
      "clean secret scan must pass",
    );
    assert(
      (await runGuard(dir, "check_raw_styles.ts")).success,
      "clean styles must pass",
    );
  }));
