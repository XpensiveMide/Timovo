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
const queue=fs.readFileSync(new URL("supabase/migrations/20261223043600_support_case_admin_activity_timeline.sql",root),"utf8");
assert.match(queue,/from \(\s*select \* from public\.support_cases\s*where status not in \('resolved','closed'\)[\s\S]*?updated_at asc, id asc\s*limit greatest\(1,least\(coalesce\(p_limit,100\),200\)\)\s*\) c\)/);
assert.match(queue,/order by case when c\.priority='urgent' then 0 when c\.priority='high' then 1 else 2 end,c\.updated_at asc,c\.id asc/);
assert.match(queue,/private\.timovo_session_is_active\(\)/);
assert.match(queue,/public\.assert_admin_mfa\(\)/);
assert.match(queue,/limit 50/);
console.log("TIMOVO support queue, private triage, audit and reply checks passed.");
