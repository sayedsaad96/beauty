import upload from "../../../contracts/commands/media.requestUpload.request.json" with {
  type: "json",
};
import finalize from "../../../contracts/commands/media.finalize.request.json" with {
  type: "json",
};
import read from "../../../contracts/commands/media.signedRead.request.json" with {
  type: "json",
};
import platformUpload from "../../../contracts/commands/admin.platformMedia.requestUpload.request.json" with {
  type: "json",
};
import platformFinalize from "../../../contracts/commands/admin.platformMedia.finalize.request.json" with {
  type: "json",
};
import platformPublish from "../../../contracts/commands/admin.platformMedia.publish.request.json" with {
  type: "json",
};
import type { TransactionSql } from "npm:postgres@4.2.0";
import type { CommandRoute } from "../_shared/command.ts";
import { compileRequest } from "../_shared/validate.ts";
import { inspectImage, sha256Hex } from "./image.ts";
import { type StorageAdapter, StorageObjectTooLarge } from "./storage.ts";
import {
  type PlatformPublicationLease,
  publishPlatformMedia,
} from "./platform.ts";

export const assetRoutes = new Map<string, CommandRoute>([
  ["media.requestUpload", {
    principals: ["authenticated"],
    validate: compileRequest(upload),
  }],
  ["media.finalize", {
    principals: ["authenticated"],
    validate: compileRequest(finalize),
  }],
  ["media.signedRead", {
    principals: ["authenticated"],
    validate: compileRequest(read),
  }],
  ["admin.platformMedia.requestUpload", {
    principals: ["authenticated"],
    validate: compileRequest(platformUpload),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.platformMedia.finalize", {
    principals: ["authenticated"],
    validate: compileRequest(platformFinalize),
    mfa: { maxAgeSeconds: 300 },
  }],
  ["admin.platformMedia.publish", {
    principals: ["authenticated"],
    validate: compileRequest(platformPublish),
    mfa: { maxAgeSeconds: 300 },
  }],
]);
type RunTransaction = <T>(
  work: (tx: TransactionSql) => Promise<T>,
) => Promise<T>;
type Asset = {
  id: string;
  bucket: string;
  path_full: string;
  path_thumb: string;
  mime: string;
  bytes: number;
  max_bytes: number;
  status: string;
};
type Result =
  & { entity_id: string; state: string; next_action: string | null }
  & Record<string, unknown>;
/** Each DB phase commits before storage access; only verified data reaches SQL. */
export async function executeAssetCommand(
  name: string,
  request: Record<string, unknown>,
  run: RunTransaction,
  storage: StorageAdapter,
): Promise<unknown> {
  const body = JSON.stringify(request);
  const platform = name.startsWith("admin.platformMedia.");
  if (
    name === "media.requestUpload" ||
    name === "admin.platformMedia.requestUpload"
  ) {
    const result = await run(async (tx) => {
      const rows = await (platform
        ? tx`select command.platform_media_request_upload(${body}::text::jsonb) as response`
        : tx`select command.media_request_upload(${body}::text::jsonb) as response`);
      return rows[0].response as Result;
    });
    const lookup = JSON.stringify({
      ...request,
      aggregate_id: result.entity_id,
    });
    const asset = await run(async (tx) => {
      const rows = await (platform
        ? tx`select command.platform_media_asset_context(${lookup}::text::jsonb) as response`
        : tx`select command.media_asset_context(${lookup}::text::jsonb) as response`);
      return rows[0].response as Asset;
    });
    if (asset.status !== "UPLOADING") return { ...result, state: asset.status };
    const [full, thumb] = await Promise.all([
      storage.createUploadUrl(asset.bucket, asset.path_full),
      storage.createUploadUrl(asset.bucket, asset.path_thumb),
    ]);
    return { ...result, next_action: JSON.stringify({ full, thumb }) };
  }
  if (name === "admin.platformMedia.publish") {
    const result = await publishPlatformMedia(
      () =>
        run(async (tx) =>
          (await tx`
        select command.platform_media_publish_prepare(${body}::text::jsonb) as response
      `)[0].response as PlatformPublicationLease | { result: unknown }
        ),
      (operationId) =>
        run(async (tx) =>
          (await tx`
        select command.platform_media_publish_commit(${operationId}::uuid) as response
      `)[0].response
        ),
      storage,
    );
    return result;
  }
  if (name === "media.signedRead") {
    const { result, asset } = await run(async (tx) => {
      const result =
        (await tx`select command.media_signed_read(${body}::text::jsonb) as response`)[
          0
        ].response as Result;
      const asset =
        (await tx`select command.media_asset_context(${body}::text::jsonb) as response`)[
          0
        ].response as Asset;
      return { result, asset };
    });
    const payload = request.payload as { rendition: string };
    return {
      ...result,
      next_action: await storage.createReadUrl(
        asset.bucket,
        payload.rendition === "full" ? asset.path_full : asset.path_thumb,
        60,
      ),
    };
  }
  if (name !== "media.finalize" && name !== "admin.platformMedia.finalize") {
    throw new Error("Invalid media command");
  }
  const asset = await run(async (tx) => {
    const rows = await (platform
      ? tx`select command.platform_media_asset_context(${body}::text::jsonb) as response`
      : tx`select command.media_asset_context(${body}::text::jsonb) as response`);
    return rows[0].response as Asset;
  });
  let verified: Record<string, unknown> = { valid: false };
  if (asset.status === "UPLOADING") {
    let full: Uint8Array, thumb: Uint8Array;
    try {
      [full, thumb] = await Promise.all([
        storage.download(asset.bucket, asset.path_full, Number(asset.bytes)),
        storage.download(
          asset.bucket,
          asset.path_thumb,
          Number(asset.max_bytes),
        ),
      ]);
    } catch (error) {
      if (!(error instanceof StorageObjectTooLarge)) throw error;
      full = new Uint8Array();
      thumb = new Uint8Array();
    }
    try {
      if (full.length !== Number(asset.bytes)) throw new Error("INVALID_IMAGE");
      const info = inspectImage(full, asset.mime);
      inspectImage(thumb, asset.mime, 480);
      verified = {
        valid: true,
        width: info.width,
        height: info.height,
        hash: await sha256Hex(full),
      };
    } catch {
      verified = { valid: false };
    }
  }
  const data = JSON.stringify(verified);
  const result = await run(async (tx) => {
    const rows = await (platform
      ? tx`select command.platform_media_finalize(${body}::text::jsonb, ${data}::text::jsonb) as response`
      : tx`select command.media_finalize(${body}::text::jsonb, ${data}::text::jsonb) as response`);
    return rows[0].response as Result;
  });
  if (result.state === "REJECTED") {
    await storage.remove(asset.bucket, [asset.path_full, asset.path_thumb]);
  }
  return result;
}
