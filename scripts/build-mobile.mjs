import { mkdir, copyFile } from "node:fs/promises";
import { resolve } from "node:path";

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

console.log("Prepared the complete TIMOVO web application for local Capacitor packaging.");
