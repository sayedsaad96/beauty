import { mkdirSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";

const args = process.argv.slice(2);
const sha256List = [];
let packageName = "";
let output = "";
let allowStagingPlaceholder = false;

for (let i = 0; i < args.length; i++) {
  const flag = args[i];
  if (flag === "--allow-staging-placeholder") {
    allowStagingPlaceholder = true;
  } else if (flag === "--package" && args[i + 1]) {
    packageName = args[++i];
  } else if (flag === "--sha256" && args[i + 1]) {
    sha256List.push(args[++i].trim().toUpperCase());
  } else if (flag === "--output" && args[i + 1]) {
    output = args[++i];
  } else {
    throw new Error(`Invalid argument: ${flag}`);
  }
}

if (!/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/.test(packageName)) {
  throw new Error(`Invalid Android package name: ${packageName}`);
}
if (!allowStagingPlaceholder && packageName.startsWith("com.example.")) {
  throw new Error(
    `Refusing placeholder package ${packageName} without --allow-staging-placeholder (OD-06).`,
  );
}
if (!sha256List.length) {
  throw new Error("At least one --sha256 fingerprint is required.");
}
const shaPattern = /^(?:[0-9A-F]{2}:){31}[0-9A-F]{2}$/;
for (const fp of sha256List) {
  if (!shaPattern.test(fp)) {
    throw new Error(`Invalid SHA-256 certificate fingerprint: ${fp}`);
  }
}
if (!output) {
  throw new Error("Missing --output path.");
}

const payload = [
  {
    relation: ["delegate_permission/common.handle_all_urls"],
    target: {
      namespace: "android_app",
      package_name: packageName,
      sha256_cert_fingerprints: sha256List,
    },
  },
];

mkdirSync(dirname(output), { recursive: true });
writeFileSync(output, JSON.stringify(payload, null, 2) + "\n", "utf8");
console.log(`Wrote assetlinks.json for ${packageName} to ${output}`);
