import invite from "../../../contracts/commands/brand.inviteMember.request.json" with {
  type: "json",
};
import accept from "../../../contracts/commands/brand.acceptInvite.request.json" with {
  type: "json",
};
import access from "../../../contracts/commands/brand.setMemberAccess.request.json" with {
  type: "json",
};
import revoke from "../../../contracts/commands/brand.revokeMember.request.json" with {
  type: "json",
};
import type { TransactionSql } from "npm:postgres@4.2.0";
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";

export const teamRoutes = new Map<string, CommandRoute>([
  ["brand.inviteMember", {
    principals: ["authenticated"],
    validate: compileRequest(invite),
  }],
  ["brand.acceptInvite", {
    principals: ["authenticated"],
    validate: compileRequest(accept),
  }],
  ["brand.setMemberAccess", {
    principals: ["authenticated"],
    validate: compileRequest(access),
  }],
  ["brand.revokeMember", {
    principals: ["authenticated"],
    validate: compileRequest(revoke),
  }],
]);
export const teamStatements = new Map<
  string,
  (tx: TransactionSql, body: string) => Promise<{ response: unknown }[]>
>([
  [
    "brand.inviteMember",
    (tx, body) =>
      tx`select command.brand_invite_member(${body}::text::jsonb) as response`,
  ],
  [
    "brand.acceptInvite",
    (tx, body) =>
      tx`select command.brand_accept_invite(${body}::text::jsonb) as response`,
  ],
  [
    "brand.setMemberAccess",
    (tx, body) =>
      tx`select command.brand_set_member_access(${body}::text::jsonb) as response`,
  ],
  [
    "brand.revokeMember",
    (tx, body) =>
      tx`select command.brand_revoke_member(${body}::text::jsonb) as response`,
  ],
]);
/** Only the server's trusted LINK_DOMAIN may supply the share-link origin. */
export function teamResponse(
  name: string,
  response: unknown,
  linkDomain: string | undefined,
): unknown {
  if (
    name !== "brand.inviteMember" || !response ||
    typeof response !== "object" || !("next_action" in response)
  ) return response;
  const value = response as Record<string, unknown>;
  if (
    typeof value.next_action !== "string" ||
    !/^[0-9a-f]{64}$/.test(value.next_action)
  ) throw new Error("Invalid invite token");
  if (!linkDomain) throw new Error("LINK_DOMAIN is required for invitations");
  const origin = new URL(linkDomain);
  if (
    origin.protocol !== "https:" || origin.username || origin.password ||
    origin.pathname !== "/" || origin.search || origin.hash
  ) throw new Error("Invalid LINK_DOMAIN");
  return {
    ...value,
    next_action: new URL(`/team/invite/${value.next_action}`, origin)
      .toString(),
  };
}
