import fs from "node:fs";
import assert from "node:assert/strict";
const root=new URL("../",import.meta.url);
const html=fs.readFileSync(new URL("index.html",root),"utf8");
const migrations=fs.readdirSync(new URL("supabase/migrations/",root))
 .filter(x=>x.endsWith(".sql"))
 .map(x=>fs.readFileSync(new URL("supabase/migrations/"+x,root),"utf8"))
 .join(String.fromCharCode(10));
assert.match(migrations,/support_case_internal_notes/);
assert.match(migrations,/support_case_audit_events/);
assert.match(migrations,/audit_support_case_activity/);
assert.match(migrations,/admin_triage_support_case/);
assert.match(migrations,/assert_admin_mfa/);
assert.match(migrations,/internal_note_added/);
assert.ok(migrations.includes("priority in ('normal','high','urgent')"));
assert.match(html,/Audit timeline/);
assert.match(html,/admin_triage_support_case/);
assert.match(html,/Internal triage notes/);
assert.match(html,/ADMIN ONLY/);
assert.match(html,/Save priority and internal note/);
assert.match(html,/Normal priority/);
assert.match(html,/High priority/);
assert.match(html,/Urgent priority/);
assert.match(html,/admin_list_support_cases/);
assert.match(html,/admin_reply_support_case/);
assert.match(html,/customer_send_support_message/);
assert.ok(html.includes('window.timovoAccountRole===\"admin\"'));
assert.match(migrations,/support_case_intake_rate_limits/);
assert.match(migrations,/enforce_support_case_intake_rate_limit/);
assert.match(migrations,/support_case_intake_rate_limit_before_insert/);
assert.match(migrations,/up to three new support cases per hour/);
assert.match(migrations,/call 112/);
console.log("TIMOVO support queue, private triage, audit and reply checks passed.");
