import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const start = html.indexOf('const phone=document.createElement("a");');
assert.ok(start >= 0, "Assigned-driver direct-call control exists");
const end = html.indexOf("\n  }\n }\n}", start);
assert.ok(end > start, "Assigned-driver call block can be isolated");
const block = html.slice(start, end);
assert.match(block, /phone\.href="tel:"\+safePhone/);
assert.match(block, /phone\.addEventListener\("click",event=>/);
assert.match(block, /window\.confirm\("Your phone number may be visible to the driver during this direct call\. Continue\?"\)/);
assert.match(block, /event\.preventDefault\(\)/);
assert.match(block, /Your mobile carrier may charge; your number may be visible to the driver/);
assert.match(html, /Call Nigeria's emergency number 112 first/);
assert.match(html, /does not dispatch emergency responders/);
console.log("Direct-call phone-number exposure requires explicit passenger confirmation.");

assert.match(html, /Phone numbers are not verified by TIMOVO/);
assert.match(html, /contacts are not automatically alerted/);
