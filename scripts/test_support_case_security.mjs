import fs from "node:fs";
import assert from "node:assert/strict";

const read = path => fs.readFileSync(new URL("../" + path, import.meta.url), "utf8");
const html = read("index.html");
const base = read("supabase/migrations/20261215190000_create_secure_support_case_center.sql");
const partnership = read("supabase/migrations/20261220102000_accept_partnership_support_cases.sql");
const audit = read("supabase/migrations/20261223043500_support_case_audit_and_admin_triage.sql");
const timeline = read("supabase/migrations/20261223043600_support_case_admin_activity_timeline.sql");
const preserve = read("supabase/migrations/20261223043700_preserve_support_internal_notes_after_admin_deletion.sql");
const priority = read("supabase/migrations/20261223043800_support_case_high_priority_tier.sql");

// Private-by-default tables and participant-only reads.
assert.match(base, /alter table public\.support_cases enable row level security/i);
assert.match(base, /alter table public\.support_case_messages enable row level security/i);
assert.match(base, /revoke all on public\.support_cases from anon,authenticated/i);
assert.match(base, /revoke all on public\.support_case_messages from anon,authenticated/i);
assert.match(base, /support_cases_participant_select[\s\S]*?user_id=\(select auth\.uid\(\)\)/i);
assert.match(base, /support_case_messages_participant_select[\s\S]*?c\.user_id=\(select auth\.uid\(\)\)/i);

// Customer RPCs enforce ownership, booking association, input limits and closed-case rules.
assert.match(base, /customer_open_support_case[\s\S]*?char_length\(btrim\(p_subject\)\) not between 5 and 120/i);
assert.match(base, /customer_open_support_case[\s\S]*?char_length\(btrim\(p_message\)\) not between 10 and 3000/i);
assert.match(base, /v_booking\.customer_id<>v_user and v_booking\.driver_id<>v_user/i);
assert.match(base, /customer_send_support_message[\s\S]*?where id=p_case_id and user_id=v_user for update/i);
assert.match(base, /v_case\.status in \('resolved','closed'\)/i);
assert.match(base, /customer_list_support_cases[\s\S]*?where c\.user_id=v_user/i);

// Partnership support is an explicitly supported category in the later migration.
assert.match(partnership, /'partnership'/);
assert.match(html, /<option value="partnership">Business or fleet partnership<\/option>/);
assert.match(html, /customer_open_support_case/);
assert.match(html, /customer_list_support_cases/);
assert.match(html, /customer_send_support_message/);

// Admin queue and replies require MFA plus an explicit admin allow-list check.
assert.match(base, /admin_list_support_cases[\s\S]*?assert_admin_mfa\(\)/i);
assert.match(base, /admin_list_support_cases[\s\S]*?admin_users a where a\.user_id=v_user/i);
assert.match(base, /admin_reply_support_case[\s\S]*?assert_admin_mfa\(\)/i);
assert.match(base, /admin_reply_support_case[\s\S]*?admin_users a where a\.user_id=v_user/i);
assert.match(base, /admin_reply_support_case[\s\S]*?p_status not in \('in_progress','waiting_for_user','resolved','closed'\)/i);
assert.match(html, /admin_list_support_cases/);
assert.match(html, /admin_reply_support_case/);

// Audit and internal notes are private; triage has active-session, MFA and admin checks.
assert.match(audit, /support_case_internal_notes[\s\S]*?enable row level security/i);
assert.match(audit, /revoke all on public\.support_case_internal_notes from public,anon,authenticated/i);
assert.match(audit, /support_case_audit_events[\s\S]*?enable row level security/i);
assert.match(audit, /revoke all on public\.support_case_audit_events from public,anon,authenticated/i);
assert.match(audit, /admin_triage_support_case[\s\S]*?timovo_session_is_active\(\)/i);
assert.match(audit, /admin_triage_support_case[\s\S]*?assert_admin_mfa\(\)/i);
assert.match(audit, /admin_triage_support_case[\s\S]*?admin_users a where a\.user_id=auth\.uid\(\)/i);
assert.match(timeline, /'audit_events'/);
assert.match(preserve, /author_id drop not null/i);
assert.match(preserve, /on delete set null/i);
assert.match(priority, /'normal','high','urgent'/);

console.log("Support Centre source regression checks passed: participant isolation, booking ownership, closed-case handling, admin MFA/allow-list, private audit notes and priority tiers.");
