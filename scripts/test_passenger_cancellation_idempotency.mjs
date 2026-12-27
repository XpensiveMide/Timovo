import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const migration=fs.readFileSync(new URL("../supabase/migrations/20261227055000_idempotent_passenger_cancellations.sql",import.meta.url),"utf8");
for(const name of ["customer_cancel_pending_booking","customer_cancel_assigned_booking"]){
 const start=migration.indexOf("create or replace function public."+name);
 const next=migration.indexOf("create or replace function public.",start+1);
 const body=migration.slice(start,next<0?migration.length:next);
 assert.ok(start>=0,"Cancellation function "+name+" must exist");
 assert.match(body,/v_booking\.status='cancelled' and v_booking\.cancelled_by=v_customer_id/);
 assert.match(body,/already_cancelled',true/);
 assert.match(body,/for update/);
 assert.match(body,/timovo_session_is_active/);
}
assert.match(migration,/not exists\([\s\S]*?notification_type='driver_offer_closed'/);
assert.equal((migration.match(/v_booking\.status='cancelled' and v_booking\.cancelled_by=v_customer_id/g)||[]).length,2);
assert.match(html,/customer_cancel_pending_booking/);
assert.match(html,/customer_cancel_assigned_booking/);
console.log("Passenger cancellation retry safety and duplicate-notification checks passed.");
