import type { TransactionSql } from "npm:postgres@4.2.0";
import archive from "../../../contracts/commands/admin.archiveEditorial.request.json" with {
  type: "json",
};
import areas from "../../../contracts/commands/admin.manageAreas.request.json" with {
  type: "json",
};
import categories from "../../../contracts/commands/admin.manageCategories.request.json" with {
  type: "json",
};
import publish from "../../../contracts/commands/admin.publishEditorial.request.json" with {
  type: "json",
};
import upsert from "../../../contracts/commands/admin.upsertEditorial.request.json" with {
  type: "json",
};
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

type Statement = (
  tx: TransactionSql,
  body: string,
) => Promise<{ response: unknown }[]>;
const commands: [
  | typeof archive
  | typeof areas
  | typeof categories
  | typeof publish
  | typeof upsert,
  Statement,
][] = [
  [
    upsert,
    (tx, body) =>
      tx`select command.admin_upsert_editorial(${body}::text::jsonb) as response`,
  ],
  [
    publish,
    (tx, body) =>
      tx`select command.admin_publish_editorial(${body}::text::jsonb) as response`,
  ],
  [
    archive,
    (tx, body) =>
      tx`select command.admin_archive_editorial(${body}::text::jsonb) as response`,
  ],
  [
    categories,
    (tx, body) =>
      tx`select command.admin_manage_categories(${body}::text::jsonb) as response`,
  ],
  [
    areas,
    (tx, body) =>
      tx`select command.admin_manage_areas(${body}::text::jsonb) as response`,
  ],
];
export const cmsRoutes = new Map<string, CommandRoute>(
  commands.map(([schema]) => [
    schema.properties.command.const,
    {
      principals: ["authenticated"],
      validate: compileRequest(schema),
      mfa: { maxAgeSeconds: 300 },
    },
  ]),
);
export const cmsStatements = new Map<string, Statement>(
  commands.map(([schema, statement]) => [
    schema.properties.command.const,
    statement,
  ]),
);
