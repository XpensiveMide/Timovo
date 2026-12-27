import { mkdir, copyFile } from "node:fs/promises";
import { resolve } from "node:path";
import { build } from "esbuild";

const root = process.cwd();
const output = resolve(root, "www");
await mkdir(output, { recursive: true });

const requiredFiles = [
  "index.html",
  "terms.html",
  "privacy.html",
  "manifests.webmanifest",
  "timovo-app-icon.svg",
  "sw.js"
];

for (const file of requiredFiles) {
  await copyFile(resolve(root, file), resolve(output, file));
}

await build({
  entryPoints: [resolve(root, "scripts/native-app-links.js")],
  outfile: resolve(output, "native-app-links.js"),
  bundle: true,
  platform: "browser",
  format: "iife",
  target: ["es2020"]
});

console.log("Prepared TIMOVO web assets and bundled native app-link handling.");
