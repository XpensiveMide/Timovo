#!/usr/bin/env node
// Zero-dependency mobile-readiness contract checks for TIMOVO's public page.
// These are static source checks, not a substitute for real Safari/device testing.
import assert from "node:assert/strict";
import fs from "node:fs";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const checks = [
  ["mobile viewport is configured without disabling user zoom",
    /<meta\s+name=["']viewport["']\s+content=["']width=device-width,initial-scale=1["']\s*>/i],
  ["layout uses border-box sizing to reduce narrow-screen overflow",
    /\*\s*\{\s*box-sizing\s*:\s*border-box\s*\}/],
  ["form controls inherit the page font for readable mobile entry",
    /button,input,select\s*\{\s*font\s*:\s*inherit\s*\}/],
  ["small-screen breakpoint collapses two-column form rows",
    /@media\s*\(max-width\s*:\s*650px\)[\s\S]*?\.row\s*\{\s*grid-template-columns\s*:\s*1fr\s*\}/],
  ["phone breakpoint adapts the main header, hero and content padding",
    /@media\s*\(max-width\s*:\s*760px\)[\s\S]*?\.top\s*\{[\s\S]*?\}[\s\S]*?\.wrap\s*\{[\s\S]*?\}[\s\S]*?\.hero\s*\{/],
  ["service cards collapse to two columns on phone widths",
    /@media\s*\(max-width\s*:\s*760px\)[\s\S]*?\.servicegrid\s*\{\s*grid-template-columns\s*:\s*repeat\(2,minmax\(0,1fr\)\)/],
  ["long content can wrap instead of forcing horizontal overflow",
    /\.status\s*\{[^}]*overflow-wrap\s*:\s*anywhere/s],
  ["the AI conversation panel is constrained to the available viewport",
    /\.timovo-ai-shell\s*\{[^}]*height\s*:\s*min\(900px,100dvh\)/s],
  ["the AI compose row allows its text field to shrink on narrow screens",
    /\.timovo-ai-compose\s*\{[^}]*display\s*:\s*flex/s && /\.timovo-ai-compose textarea\s*\{[^}]*min-width\s*:\s*0/s],
  ["reduced-motion preference disables decorative animation",
    /@media\s*\(prefers-reduced-motion\s*:\s*reduce\)[\s\S]*?animation\s*:\s*none\s*!important/],
];

for (const [description, pattern] of checks) {
  assert.ok(pattern.test(html), `FAIL: ${description}`);
  console.log(`PASS: ${description}`);
}
assert.ok(!/user-scalable\s*=\s*no|maximum-scale\s*=\s*1/i.test(html),
  "FAIL: page must not block user zoom");
console.log("PASS: mobile source contract; real-device acceptance is still required");
