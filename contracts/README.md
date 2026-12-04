# Command contracts

These draft 2020-12 JSON Schemas define shared command envelopes, error codes,
and the dictionary enums. Run the checker from the repository root with the
pinned Deno version.

```sh
deno run --lock=tool/codegen/deno.lock --frozen --allow-read=contracts,docs/architecture/data-dictionary.md tool/codegen/contracts_check.ts
```

The checker uses Ajv 8.20.0 and resolves schema IDs from files in the
repository. The first run can populate Deno's npm cache from the lockfile. The
checker compiles the schemas and compares `enums.json` with the dictionary even
when the fixture directory is empty. Each `$defs` entry in `enums.json` contains
a named enum with values in dictionary order.

Name command schemas `<command>.request.json` and `<command>.response.json`
under `contracts/commands/`, for example `booking.confirm.request.json`. A
command schema must directly reference its matching shared envelope at its root
or as an immediate `allOf` member. Use a `.vN` suffix only for a breaking
contract version, for example `booking.confirm.v1.request.json`. Give every
schema a unique absolute `$id` and declare draft 2020-12.

Place fixtures directly under `contracts/fixtures/` using the schema filename,
or recursively under `contracts/fixtures/<command>/` with filenames ending in
`.request.json` or `.response.json`. The first directory identifies the command
schema, including any version suffix. Every JSON fixture must have a matching
command schema and pass it.

Edge Functions can import JSON with the `type: "json"` import attribute. From
`supabase/functions/_shared/`, the request schema is at
`../../../contracts/schemas/envelope.request.json`. Dart tests can load fixture
files with `File(...).readAsString()` and decode them with `jsonDecode`.
