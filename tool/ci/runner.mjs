import { spawnSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(fileURLToPath(new URL("../..", import.meta.url)));
process.chdir(root);
function fail(message) {
  throw new Error(message);
}
const windowsLaunchers = {
  dart: "dart.bat",
  flutter: "flutter.bat",
  npm: "npm.cmd",
};
function invoke(command, args, options) {
  const launcher = Object.hasOwn(windowsLaunchers, command)
    ? windowsLaunchers[command]
    : undefined;
  if (process.platform !== "win32" || !launcher) {
    return spawnSync(command, args, { cwd: root, ...options });
  }
  if (args.some((arg) => !/^[a-zA-Z0-9_./:=\\-]+$/.test(arg))) {
    fail("Unsafe Windows command argument");
  }
  const commandLine = [launcher, ...args].join(" ");
  return spawnSync(
    "cmd.exe",
    ["/d", "/s", "/v:off", "/c", commandLine],
    {
      cwd: root,
      windowsVerbatimArguments: true,
      ...options,
    },
  );
}
function run(command, args, options = {}) {
  const description = command === "psql"
    ? "psql: replay migrations in one transaction"
    : `${command} ${args.join(" ")}`;
  console.log(`> ${description}`);
  const result = invoke(command, args, { stdio: "inherit", ...options });
  if (result.error || result.status !== 0) {
    fail(
      `${command} failed${
        result.error ? `: ${result.error.message}` : ` (exit ${result.status})`
      }`,
    );
  }
}
function capture(command, args, options = {}) {
  const result = invoke(command, args, { encoding: "utf8", ...options });
  if (result.error || result.status !== 0) {
    fail(`${command} failed during preflight`);
  }
  return result.stdout.trim();
}
function files(dir, suffix) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = `${dir}/${entry.name}`;
    return entry.isDirectory()
      ? files(path, suffix)
      : path.endsWith(suffix)
      ? [path]
      : [];
  }).sort();
}
function deno(...args) {
  run("deno", args);
}
function verify() {
  for (const guard of ["check_raw_styles", "secret_scan", "commerce_guard"]) {
    deno("run", "--allow-read", `tool/ci/${guard}.ts`);
  }
  run("dart", [
    "format",
    "--output=none",
    "--set-exit-if-changed",
    "lib",
    "test",
  ]);
  run("flutter", ["pub", "get", "--enforce-lockfile"]);
  run("flutter", ["analyze", "--no-pub"]);
  const tests = files("test", "_test.dart");
  if (tests.length === 0) fail("No Flutter tests found");
  const testArgs = ["test", "--no-pub"];
  if (process.platform !== "win32") {
    console.log(
      "The image comparison requires the Windows baseline; run verify on Windows for golden evidence.",
    );
    testArgs.push("--name=^(?!.*token sheet matches its golden)");
  }
  run("flutter", [...testArgs, ...tests]);
  deno("fmt", "--check", "supabase/functions", "tool/codegen", "tool/ci");
  deno(
    "lint",
    "--rules-exclude=no-import-prefix",
    "supabase/functions",
    "tool/codegen",
    "tool/ci",
  );
  run("deno", ["task", "--config", "deno.json", "test"], {
    cwd: resolve(root, "supabase/functions"),
  });
  deno(
    "run",
    "--lock=tool/codegen/deno.lock",
    "--frozen",
    "--allow-read",
    "tool/codegen/contracts_check.ts",
  );
  deno(
    "run",
    "--allow-read",
    "tool/codegen/rls_matrix_from_md.ts",
    "--check",
  );
  run("npm", ["ci"], { cwd: resolve(root, "admin") });
  for (const script of ["lint", "typecheck", "test"]) {
    run("npm", ["run", script], { cwd: resolve(root, "admin") });
  }
  const guardTests = files("tool/ci", "_test.ts");
  if (guardTests.length) {
    deno("test", "--allow-read", "--allow-write", "--allow-run", ...guardTests);
  }
}
function backendConcurrency() {
  const databaseVars = [
    "TEST_CONCURRENCY_ADMIN_DB_URL",
    "TEST_EDGE_COMMAND_DB_URL",
  ];
  if (process.env.TEST_CONCURRENCY_DISPOSABLE !== "1") {
    fail("Set TEST_CONCURRENCY_DISPOSABLE=1 for an isolated local database");
  }
  const endpoints = databaseVars.map((name) => {
    let url;
    try {
      url = new URL(process.env[name]);
    } catch {
      fail(`${name} must be a PostgreSQL connection URI`);
    }
    if (
      !["postgres:", "postgresql:"].includes(url.protocol) ||
      !["127.0.0.1", "localhost", "[::1]"].includes(url.hostname) ||
      !url.username || !url.password || url.pathname.length <= 1 ||
      url.search || url.hash
    ) fail(`${name} must connect to PostgreSQL on loopback`);
    return `${url.hostname}:${url.port || "5432"}`;
  });
  const tests = files("supabase/tests/concurrency", "test.ts")
    .filter((path) => /[._]test\.ts$/.test(path));
  if (!tests.length) fail("Expected local concurrency tests");
  // postgres.js reads driver defaults from process.env. Give the test process
  // only its local test connection variables and runtime paths.
  const runtimeVars =
    /^(path|deno_dir|systemroot|windir|comspec|pathext|home|userprofile|temp|tmp|tmpdir)$/i;
  const env = Object.fromEntries(
    Object.entries(process.env).filter(([name]) =>
      runtimeVars.test(name) || databaseVars.includes(name) ||
      name === "TEST_CONCURRENCY_DISPOSABLE"
    ),
  );
  run("deno", [
    "test",
    "--config=supabase/functions/deno.json",
    "--lock=supabase/functions/deno.lock",
    "--frozen",
    "--allow-env",
    `--allow-net=${[...new Set(endpoints)].join(",")}`,
    ...tests,
  ], { env });
}
async function backend() {
  const required = [
    "CI_TEST_DATABASE_URL",
    "CI_TEST_SUPABASE_URL",
    "CI_TEST_SUPABASE_PUBLISHABLE_KEY",
    "CI_TEST_DISPOSABLE_PROJECT_REF",
    "CI_PROTECTED_PROJECT_REFS",
  ];
  for (const key of required) {
    if (!process.env[key]?.trim()) {
      fail(`${key} is required for the isolated disposable hosted test target`);
    }
  }
  const ref = process.env.CI_TEST_DISPOSABLE_PROJECT_REF;
  if (!/^[a-z0-9]{20}$/.test(ref)) fail("Invalid disposable project reference");
  const protectedRefs = process.env.CI_PROTECTED_PROJECT_REFS.split(",").map((
    value,
  ) => value.trim());
  if (protectedRefs.some((value) => !/^[a-z0-9]{20}$/.test(value))) {
    fail(
      "CI_PROTECTED_PROJECT_REFS must list valid application project references",
    );
  }
  if (protectedRefs.includes(ref)) {
    fail("Test target is a protected application project");
  }
  let url;
  let db;
  try {
    url = new URL(process.env.CI_TEST_SUPABASE_URL);
    db = new URL(process.env.CI_TEST_DATABASE_URL);
  } catch {
    fail("Invalid test endpoint URL");
  }
  if (
    !/^sb_publishable_[A-Za-z0-9_-]+$/.test(
      process.env.CI_TEST_SUPABASE_PUBLISHABLE_KEY,
    )
  ) fail("Expected a Supabase publishable key");
  if (
    url.protocol !== "https:" || url.hostname !== `${ref}.supabase.co` ||
    url.username || url.password || url.port || url.pathname !== "/" ||
    url.search || url.hash
  ) fail("Test Supabase URL does not identify the declared project");
  if (
    !["postgres:", "postgresql:"].includes(db.protocol) || !db.password ||
    !db.username || !db.pathname || db.search || db.hash
  ) {
    fail(
      "Test database URL must be a complete PostgreSQL URI without query parameters",
    );
  }
  if (db.port && db.port !== "5432") {
    fail("Database must use the session endpoint on port 5432");
  }
  const username = decodeURIComponent(db.username);
  if (
    !(db.hostname === `db.${ref}.supabase.co` ||
      (db.hostname.endsWith(".pooler.supabase.com") &&
        username === `postgres.${ref}`))
  ) fail("Database URL does not identify the declared project");
  const linked = "supabase/.temp/project-ref";
  if (existsSync(linked) && readFileSync(linked, "utf8").trim() === ref) {
    fail("Test target is the linked application project");
  }
  for (const path of files("env", ".json")) {
    let data;
    try {
      data = JSON.parse(readFileSync(path, "utf8"));
    } catch {
      fail(`Cannot inspect ${path} for target isolation`);
    }
    if (
      typeof data.SUPABASE_URL === "string" &&
      new URL(data.SUPABASE_URL).hostname === url.hostname
    ) fail(`Test target matches application configuration ${path}`);
  }
  await health(url);
  const inherited = Object.fromEntries(
    Object.entries(process.env).filter(([name]) =>
      !/^pg/i.test(name) && name.toUpperCase() !== "CI_TEST_DATABASE_URL"
    ),
  );
  const pgEnv = {
    ...inherited,
    PGHOST: db.hostname,
    PGPORT: db.port || "5432",
    PGUSER: username,
    PGPASSWORD: decodeURIComponent(db.password),
    PGDATABASE: decodeURIComponent(db.pathname.slice(1)),
    PGSSLMODE: "require",
    PGCONNECT_TIMEOUT: "10",
  };
  const pgOptions = { env: pgEnv };
  const migrations = files("supabase/migrations", ".sql");
  const suites = files("supabase/tests/database", ".test.sql");
  if (!migrations.length || !suites.length) {
    fail("Expected migrations and pgTAP suites");
  }
  capture("pg_prove", ["--version"], pgOptions);
  const preflight = `
    do $ci$
    declare
      history_present boolean;
    begin
      if exists (
        select 1 from pg_namespace where nspname in ('command', 'private', 'authz')
      ) or exists (
        select 1 from pg_proc p
        join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public' and not exists (
          select 1 from pg_depend d
          where d.classid = 'pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e'
        )
      ) or exists (
        select 1 from pg_class c
        join pg_namespace n on n.oid = c.relnamespace
        where n.nspname = 'public' and c.relkind in ('r', 'p', 'v', 'm', 'S', 'f')
          and not exists (
            select 1 from pg_depend d
            where d.classid = 'pg_class'::regclass and d.objid = c.oid and d.deptype = 'e'
          )
      ) then
        raise exception 'Disposable database is not clean';
      end if;
      if to_regclass('supabase_migrations.schema_migrations') is not null then
        execute 'select exists (select 1 from supabase_migrations.schema_migrations)'
          into history_present;
        if history_present then
          raise exception 'Disposable database has migration history';
        end if;
      end if;
    end $ci$`;
  run("psql", [
    "-X",
    "-v",
    "ON_ERROR_STOP=1",
    "--single-transaction",
    "-c",
    "select pg_advisory_xact_lock(764012)",
    "-c",
    preflight,
    ...migrations.flatMap((path) => ["-f", path]),
  ], pgOptions);
  run("pg_prove", suites, pgOptions);
  const integrationTests = files("supabase/tests/integration", "_test.ts");
  if (integrationTests.length) {
    deno(
      "test",
      "--allow-read=supabase/tests/integration",
      "--allow-env=CI_TEST_SUPABASE_URL,CI_TEST_SUPABASE_PUBLISHABLE_KEY",
      `--allow-net=${url.hostname}`,
      ...integrationTests,
    );
  } else {
    console.log(
      "Backend integration suite: not yet present; no evidence claimed.",
    );
  }
  console.log(
    "Booking concurrency suite runs via backend --local-concurrency.",
  );
  if (existsSync("tool/ci/at_coverage.ts")) {
    deno("run", "--allow-read", "--allow-write", "tool/ci/at_coverage.ts");
  } else console.log("AT coverage inventory: not yet implemented (M0-13).");
}
async function health(url) {
  const response = await fetch(
    new URL("/functions/v1/health", url),
    {
      redirect: "error",
      signal: AbortSignal.timeout(15000),
      headers: {
        apikey: process.env.CI_TEST_SUPABASE_PUBLISHABLE_KEY,
      },
    },
  );
  if (!response.ok) {
    fail(`Hosted health smoke failed with HTTP ${response.status}`);
  }
  const body = await response.json().catch(() => null);
  if (
    body?.ok !== true || typeof body.version !== "string" ||
    !/^\d+\.\d+\.\d+$/.test(body.version)
  ) {
    fail("Hosted health smoke returned an invalid response");
  }
  console.log(`Hosted health smoke passed, version ${body.version}.`);
}
function e2e() {
  run("npm", ["ci"], { cwd: resolve(root, "admin") });
  run("npm", ["run", "test:e2e"], { cwd: resolve(root, "admin") });
  if (files("integration_test", "_test.dart").length) {
    const defines = process.env.CI_E2E_DART_DEFINES_FILE;
    if (
      !defines || !/^[a-zA-Z0-9_./:\\-]+$/.test(defines) || !existsSync(defines)
    ) {
      fail(
        "CI_E2E_DART_DEFINES_FILE must name an existing test configuration file",
      );
    }
    const flutterArgs = [
      "test",
      "integration_test",
      "--flavor",
      process.env.CI_E2E_FLAVOR || "dev",
      `--dart-define-from-file=${defines}`,
    ];
    if (process.env.BEAUTY_E2E_LIVE === "true") {
      flutterArgs.push("--dart-define=BEAUTY_E2E_LIVE=true");
    }
    if (process.env.CI_E2E_FLUTTER_MACHINE === "true") {
      flutterArgs.push("--machine");
    }
    run("flutter", flutterArgs);
  } else {console.log(
      "Flutter integration suite: not yet present; no emulator evidence claimed.",
    );}
}
function build() {
  const defines = process.env.CI_DART_DEFINES_FILE ||
    "env/staging.example.json";
  if (!/^[a-zA-Z0-9_./:\\-]+$/.test(defines)) {
    fail("Invalid staging Dart defines path");
  }
  if (!existsSync(defines)) fail("Staging Dart defines file does not exist");
  run("flutter", ["pub", "get", "--enforce-lockfile"]);
  // Flutter regenerates the release plugin registrant during its build pub step.
  const staging = [
    "--release",
    "--flavor",
    "staging",
    "-t",
    "lib/main_staging.dart",
    `--dart-define-from-file=${defines}`,
  ];
  for (const target of ["apk", "appbundle"]) {
    run("flutter", ["build", target, ...staging]);
  }
  run("npm", ["ci"], { cwd: resolve(root, "admin") });
  run("npm", ["run", "build"], { cwd: resolve(root, "admin") });
  deno("run", "--allow-read", "tool/ci/secret_scan.ts");
}
try {
  const stage = process.argv[2];
  if (stage === "verify") verify();
  else if (stage === "backend" && process.argv[3] === "--local-concurrency") {
    backendConcurrency();
  } else if (stage === "backend") await backend();
  else if (stage === "e2e") e2e();
  else if (stage === "build") build();
  else fail("Usage: runner.mjs verify|backend|e2e|build");
} catch (error) {
  console.error(`CI: ${error.message}`);
  process.exitCode = 1;
}
