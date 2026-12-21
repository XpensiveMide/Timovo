import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync("index.html", "utf8");
const supportStart = html.indexOf("async function loadSupportCases()");
const supportEnd = html.indexOf("async function submitSupportCase()", supportStart);
assert.ok(supportStart >= 0 && supportEnd > supportStart, "Support workflow block must exist");
const support = html.slice(supportStart, supportEnd);

assert.match(support, /const actionUserId=currentUser\?\.id;const actionRole=window\.timovoAccountRole/);
assert.match(support, /actionRole!=="admin"/);
assert.match(support, /actionRole!=="passenger"/);
assert.match(support, /currentUser\?\.id!==actionUserId\|\|window\.timovoAccountRole!==actionRole/);
assert.match(support, /admin_reply_support_case/);
assert.match(support, /customer_send_support_message/);
assert.match(support, /Reply could not be confirmed/);

console.log("Support reply account-isolation checks passed.");
