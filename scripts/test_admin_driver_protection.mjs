import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const app=readFileSync("index.html","utf8");
const admin=readFileSync("supabase/migrations/20261223025500_admin_mfa_driver_protection_review_workflow.sql","utf8").toLowerCase();
const adminPrivileges=readFileSync("supabase/migrations/20261223025500_admin_mfa_driver_protection_review_workflow.sql","utf8").toLowerCase();
const payout=readFileSync("supabase/migrations/20261223030500_block_paid_dispute_closure_without_payout_ledger.sql","utf8").toLowerCase();
const reconciliation=readFileSync("supabase/migrations/20261231230000_reconcile_driver_cancellation_mfa_and_actor_role.sql","utf8").toLowerCase();
const compensationRead=readFileSync("supabase/migrations/20261229100000_require_active_session_for_compensation_reads.sql","utf8").toLowerCase();
const compensationRepair=readFileSync("supabase/migrations/20261231240000_reconcile_declined_driver_compensation_amount.sql","utf8").toLowerCase();
for(const token of ["private.timovo_session_is_active()","coalesce(auth.jwt()->>'aal','aal1')<>'aal2'","public.admin_users","revoke all on function public.admin_list_driver_cancellation_reviews","revoke all on function public.admin_review_driver_cancellation","revoke all on function public.admin_list_driver_payment_disputes"])
 assert.ok(admin.includes(token.toLowerCase()),"Missing admin MFA safeguard: "+token);
assert.ok(payout.includes("driver-paid closure is unavailable until timovo has a verified payout record"),"Paid closure must remain disabled until a real payout ledger exists.");

const disputeResolution=readFileSync("supabase/migrations/20261223030000_store_driver_payment_resolution_reference.sql","utf8").toLowerCase();
// The payment-dispute review RPC is intentionally split from the earlier
// privilege-hardening migration. Between those migrations, direct DML is
// revoked and no replacement write RPC exists; the final RPC is MFA-gated.
assert.ok(admin.includes("revoke insert,update,delete on public.driver_payment_disputes from authenticated"),"The first protection migration must revoke direct dispute writes.");
assert.ok(!admin.includes("create or replace function public.admin_review_driver_payment_dispute"),"The dispute-resolution RPC must not be assumed to exist before its later migration.");
assert.ok(disputeResolution.includes("create or replace function public.admin_review_driver_payment_dispute(p_dispute_id uuid,p_status text,p_resolution_note text,p_resolution_reference text default null)"),"The later migration must install the complete dispute-resolution RPC signature.");
assert.ok(disputeResolution.includes("private.timovo_session_is_active()"),"Dispute resolution must require an active TIMOVO session.");
assert.ok(disputeResolution.includes("coalesce(auth.jwt()->>'aal','aal1')<>'aal2'"),"Dispute resolution must require administrator MFA.");
assert.ok(disputeResolution.includes("p_status='resolved_driver_paid' and char_length"),"Paid closure must require a non-empty provider reference.");
assert.ok(disputeResolution.includes("where id=p_dispute_id and status in ('open','investigating','needs_information')"),"Dispute resolution must use a conditional state claim.");
assert.ok(disputeResolution.includes("case when p_status='resolved_driver_paid' then btrim(p_resolution_reference) else null end"),"Only a verified paid outcome may retain a resolution reference.");
assert.ok(disputeResolution.includes("revoke all on function public.admin_review_driver_payment_dispute(uuid,text,text,text) from public,anon"),"Dispute resolution must not be callable by public or anon.");
assert.ok(disputeResolution.includes("grant execute on function public.admin_review_driver_payment_dispute(uuid,text,text,text) to authenticated"),"The MFA-gated dispute RPC must remain callable by authenticated administrators.");


// The reconciliation migration creates new permissive admin policies after the
// global session-policy migration, so it must explicitly retain active-session
// and AAL2 checks for both read and write policy paths.
assert.ok(reconciliation.includes("create policy admin_manage_cancellation_reviews"),"Cancellation review admin policy must be restored.");
assert.ok(reconciliation.includes("create policy admin_manage_payment_disputes"),"Payment dispute admin policy must be restored.");
assert.ok(adminPrivileges.includes("revoke insert,update,delete on public.driver_cancellation_reviews from authenticated"),"Authenticated direct DML must remain revoked; admin writes must use the MFA RPC.");
assert.ok(adminPrivileges.includes("revoke insert,update,delete on public.driver_payment_disputes from authenticated"),"Authenticated direct dispute DML must remain revoked; admin writes must use the MFA RPC.");
assert.equal(reconciliation.split("private.timovo_session_is_active()").length-1,4,"Both admin policies must enforce active sessions in USING and WITH CHECK.");
assert.equal(reconciliation.split("coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'").length-1,4,"Both admin policies must enforce AAL2 in USING and WITH CHECK.");

// Compensation read access must expire with the driver's TIMOVO session.
assert.ok(compensationRead.includes("private.timovo_session_is_active()"),"Driver compensation reads must require an active TIMOVO session.");
assert.ok(compensationRead.includes("driver_id=auth.uid()"),"Driver compensation reads must remain owner-scoped.");

// Declined decisions carry no fictitious compensation amount, including repair
// of historical placeholder values before the stricter invariant is installed.
assert.ok(compensationRepair.includes("update public.driver_cancellation_compensations"));
assert.ok(compensationRepair.includes("set amount = null"));
assert.ok(compensationRepair.includes("where decision_status = 'declined'"));
assert.ok(compensationRepair.includes("(decision_status='declined' and amount is null)"));
assert.ok(compensationRepair.includes("(decision_status in ('approved','paid') and amount is not null and amount>0)"));
assert.ok(compensationRepair.includes("values(p_review_id,v_review.booking_id,v_review.driver_id,null,'declined'"),"Declined decisions must not create a placeholder amount.");

assert.ok(app.includes('db.rpc("admin_list_driver_cancellation_reviews"'),"Admin cancellation queue is not wired.");
assert.ok(app.includes('db.rpc("admin_list_driver_payment_disputes"'),"Admin payment dispute queue is not wired.");
assert.ok(app.includes('db.rpc("admin_review_driver_cancellation"'),"Admin cancellation review is not wired.");
assert.ok(app.includes('db.rpc("admin_review_driver_payment_dispute"'),"Admin payment review is not wired.");
assert.ok(app.includes('if(target==="adminDriverProtection")'),"Existing Driver Protection admin navigation must remain connected.");
assert.ok(app.includes('"adminCancelReviewRows","adminPaymentDisputeRows"'),"Admin review queue data must clear when MFA locks.");


const paidGuard=readFileSync("supabase/migrations/20261223030500_block_paid_dispute_closure_without_payout_ledger.sql","utf8").toLowerCase();
assert.ok(paidGuard.includes("driver-paid closure is unavailable until timovo has a verified payout record"),"Do not allow a paid closure without a verified payout ledger.");
assert.ok(!app.includes('["resolved_driver_paid","Resolved · driver paid (reference required)"]'),"Admin UI must not offer unverified paid closure.");

const cancellationFix=readFileSync("supabase/migrations/20261223031000_capture_assigned_driver_cancellation_when_assignment_cleared.sql","utf8").toLowerCase();
assert.ok(cancellationFix.includes("old.driver_id is not null"),"Cancellation capture must use the pre-cancellation assigned driver.");
assert.ok(!cancellationFix.includes("new.driver_id is not null"),"Cancellation capture must still work if cancellation clears the assignment.");
assert.ok(cancellationFix.includes("new.cancelled_by"),"Cancellation actor must not be guessed from the passenger account.");
assert.ok(cancellationFix.includes("alter column cancelled_by drop not null"),"Unknown cancellation actor must not block cancellation.");

assert.ok(app.includes('id="driverCancellationReviewPanel"'),"Drivers need their own cancellation review history.");
assert.ok(app.includes('db.from("driver_cancellation_reviews")'),"Driver cancellation history must load from its own RLS-protected records.");
assert.ok(app.includes("latestDriverCancellationReviewLoad++"),"Account changes must invalidate pending cancellation-history reads.");
assert.ok(app.includes('"driverCancellationReviewList","driverCancellationReviewStatus"'),"Account changes must clear cancellation-history content.");

assert.ok(!app.includes('from("driver_cancellation_reviews").update'),"Admin cancellation changes must not bypass the MFA-checked RPC.");
assert.ok(!app.includes('from("driver_payment_disputes").update'),"Admin payment changes must not bypass the MFA-checked RPC.");

const actorClassification=readFileSync("supabase/migrations/20261223031500_classify_driver_cancellation_actor.sql","utf8").toLowerCase();
const actorNormalization=readFileSync("supabase/migrations/20261223032000_normalize_driver_cancellation_actor_classification.sql","utf8").toLowerCase();
const adminUi=readFileSync("index.html","utf8").toLowerCase();
assert.ok(actorClassification.includes("old.driver_id is not null"),"Cancellation capture must use the pre-cancellation driver.");
assert.ok(actorClassification.includes("new.cancelled_by=old.driver_id"),"Driver cancellations must be classified.");
assert.ok(actorClassification.includes("new.cancelled_by=old.customer_id"),"Passenger cancellations must be classified.");
assert.ok(actorClassification.includes("admin_or_system"),"Admin/system cancellations must be classified.");
assert.ok(actorClassification.includes("unknown"),"Unknown cancellation actors must remain representable.");
assert.ok(actorNormalization.includes("admin_or_system"),"Final actor constraint must allow admin/system classification.");

// The admin readiness summary must mirror the Ekiti document gates used by SQL.
assert.ok(adminUi.includes('latestreviewdocument(driverdocs, "ekiti_riding_permit")'),"Admin readiness must load the latest Ekiti riding permit.");
assert.ok(adminUi.includes('ridingpermit: currentridingpermit'),"Admin readiness must expose riding-permit status.");
assert.ok(adminUi.includes('latestreviewdocument(docs, "ekiti_vehicle_inspection")'),"Admin readiness must load the Ekiti vehicle inspection certificate.");
assert.ok(adminUi.includes('!isekitidriver || current(ekitiinspection, true)'),"Admin vehicle readiness must require a current Ekiti inspection certificate for Ekiti operations.");

assert.ok(adminUi.includes("readiness.ridingpermit"),"Admin dispatch-readiness decisions and checklist must include the Ekiti riding permit.");
console.log("Admin driver protection review contract tests passed.");
