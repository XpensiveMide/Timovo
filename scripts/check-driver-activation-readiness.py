#!/usr/bin/env python3
"""Static release gates for TIMOVO driver approval and dispatch activation."""
from pathlib import Path
import sys
foundation = Path("supabase/migrations/202612100001_vehicle_verification_foundation.sql").read_text()
readiness = Path("supabase/migrations/20261223045056_tighten_launch_readiness_driver_fare_profile_gate.sql").read_text()
license_gate = Path("supabase/migrations/20261214023000_require_latest_driver_identity_and_license.sql").read_text()
checks = {
 "driver must be approved before availability changes": "v_driver.verification_status <> 'approved'" in foundation,
 "online activation requires a locally active service area": "s.is_active = true" in foundation and "p_available and not exists" in foundation,
 "online activation requires at least one approved vehicle": "v.verification_status = 'approved'" in foundation and "v_driver.vehicle_arrangement in" in foundation,
 "vehicle approval requires approved registration document": "document_type = 'vehicle_registration'" in foundation and "review_status = 'approved'" in foundation,
 "vehicle approval requires approved insurance document": "document_type = 'insurance'" in foundation and "review_status = 'approved'" in foundation,
 "vehicle approval requires complete identifying details": "nullif(btrim(v_vehicle.plate_number),'') is null" in foundation,
 "vehicle approval checks admin identity": "Administrator access required" in foundation,
 "pilot readiness requires current driver licence": "public.driver_has_current_license(d.id)" in readiness,
 "pilot readiness requires approved vehicle documents": "public.vehicle_has_current_documents(v.id)" in readiness,
 "pilot readiness requires active payout recipient": "r.status='active'" in readiness and "r.confirmed_by_driver_at is not null" in readiness,
 "pilot readiness requires complete FairFare profile": "p.target_driver_earnings is not null" in readiness and "p.vehicle_access_cost_per_trip is not null" in readiness,
 "pilot readiness requires fresh verified local fuel data": "f.observed_at>=now()-interval '72 hours'" in readiness and "f.verified_at>=now()-interval '72 hours'" in readiness,
 "licence migration requires latest identity and licence documents": "driver_has_current_license" in license_gate or "driver_identity" in license_gate.lower(),
}

availability = Path("supabase/migrations/20261229190000_require_current_documents_before_driver_online.sql").read_text()
checks.update({
 "going online rechecks the latest approved current driver licence": "public.driver_has_current_license(v_user_id)" in availability,
 "going online requires at least one approved vehicle with current required documents": "public.vehicle_has_current_documents(v.id)" in availability and "v.verification_status = 'approved'" in availability,
 "availability RPC retains active local service-area check": "s.is_active = true" in availability and "s.country = 'Nigeria'" in availability,
 "availability RPC remains authenticated-only": "revoke all on function public.driver_set_availability(boolean) from public, anon" in availability and "grant execute on function public.driver_set_availability(boolean) to authenticated" in availability,
})


ekiti_permit = Path("supabase/migrations/20261231270000_require_ekiti_motorcycle_riding_permit.sql").read_text()
ekiti_permit_write = Path("supabase/migrations/20261231310000_enforce_ekiti_riding_permit_write_guards.sql").read_text()
app = Path("index.html").read_text(encoding="utf-8")
checks.update({
 "Ekiti riding permit is allowed by the driver-document database constraint": "driver_verification_documents_document_type_check" in ekiti_permit_write and "'ekiti_riding_permit'" in ekiti_permit_write,
 "Ekiti riding permit upload and approval require future expiry at database boundary": "new.document_type in ('drivers_license','ekiti_riding_permit')" in ekiti_permit_write and "new.valid_until is null" in ekiti_permit_write,
 "Ekiti permit upload takes driver offline unless an active trip must finish": "'identity','drivers_license','ekiti_riding_permit'" in ekiti_permit_write and "b.status in ('accepted','arrived','in_progress')" in ekiti_permit_write,

 "Ekiti motorcycle operators need a latest approved permit with future expiry": "'ekiti_riding_permit'" in ekiti_permit and "l.valid_until > ((now() at time zone 'Africa/Lagos')::date)" in ekiti_permit,
 "Ekiti permit is required only when the driver has an approved motorcycle": "p.operating_state = 'ekiti'" in ekiti_permit and "lower(btrim(v.vehicle_type)) = 'motorcycle'" in ekiti_permit and "v.verification_status = 'approved'" in ekiti_permit,
 "permit review uses the existing active-session and MFA safeguards": "private.timovo_session_is_active()" in ekiti_permit and "perform public.assert_admin_mfa()" in ekiti_permit,
 "rejected Ekiti permit forces the driver offline": "'ekiti_riding_permit')" in ekiti_permit and "set is_available = false" in ekiti_permit,
 "driver app offers a dedicated Ekiti riding-permit upload": '<option value="ekiti_riding_permit">' in app,
 "driver app requires a future expiry date for the Ekiti permit": 'type==="ekiti_riding_permit"' in app and 'validUntil<=localDateString()' in app,
 "client readiness checks current permit for approved Ekiti motorcycles": "requiresEkitiRidingPermit" in app and "hasCurrentEkitiPermit" in app,
})

ekiti_vio = Path("supabase/migrations/20261231280000_require_ekiti_vehicle_inspection_certificate.sql").read_text()
ekiti_vio_type = Path("supabase/migrations/20261231290000_allow_ekiti_vehicle_inspection_document_type.sql").read_text()
ekiti_vio_write = Path("supabase/migrations/20261231300000_enforce_ekiti_vehicle_inspection_write_guards.sql").read_text()
checks.update({
 "Ekiti inspection uploads require future expiry at database write boundary": "new.document_type in ('insurance','roadworthiness','ekiti_vehicle_inspection')" in ekiti_vio_write and "new.valid_until is null" in ekiti_vio_write,
 "latest Ekiti inspection evidence cannot be superseded during approval": "'vehicle_registration','insurance','roadworthiness','ekiti_vehicle_inspection'" in ekiti_vio_write and "newer.submitted_at,newer.id" in ekiti_vio_write,
 "database document-type constraint explicitly permits Ekiti inspection evidence": "vehicle_verification_documents_document_type_check" in ekiti_vio_type and "'ekiti_vehicle_inspection'" in ekiti_vio_type,
 "Ekiti vehicles require latest approved inspection certificate with future expiry": "'ekiti_vehicle_inspection'" in ekiti_vio and "l.valid_until > ((now() at time zone 'Africa/Lagos')::date)" in ekiti_vio,
 "Ekiti inspection requirement is based on driver's operating state": "lower(btrim(d.operating_state)) as operating_state" in ekiti_vio and "operating_state = 'ekiti'" in ekiti_vio,
 "Ekiti inspection approval retains active-session and MFA checks": "private.timovo_session_is_active()" in ekiti_vio and "perform public.assert_admin_mfa()" in ekiti_vio,
 "rejected Ekiti inspection evidence takes vehicle and driver offline": "'ekiti_vehicle_inspection')" in ekiti_vio and "set is_available = false" in ekiti_vio and "set verification_status = 'pending'" in ekiti_vio,
 "driver app offers Ekiti Vehicle Inspection Certificate upload": '<option value="ekiti_vehicle_inspection">' in app,
 "driver app requires future expiry and state match for Ekiti inspection": 'type==="ekiti_vehicle_inspection"' in app and 'validUntil<=localDateString()' in app and 'vehicleDriverContext.operating_state' in app,
 "client vehicle readiness requires current Ekiti inspection evidence": 'latest("ekiti_vehicle_inspection")' in app and '(!isEkiti||current(ekitiInspection,true))' in app,
})


parcel_compliance = Path("supabase/migrations/20261231320000_require_explicit_parcel_compliance_approvals.sql").read_text()
checks.update({
 "motorcycle parcel legal authority cannot be waived as not required": "p_service_mode='motorcycle_parcel'" in parcel_compliance and "v_key in ('legal_authority','local_permits')" in parcel_compliance and "v_status='not_required'" in parcel_compliance,
 "motorcycle parcel local permits cannot be waived as not required": "Motorcycle parcel delivery requires approved legal-authority and local-permit evidence" in parcel_compliance,
 "parcel compliance approval changes retain active-session and admin MFA checks": "private.timovo_session_is_active()" in parcel_compliance and "perform public.assert_admin_mfa()" not in parcel_compliance and "auth.jwt()->>'aal'" in parcel_compliance and "public.admin_users" in parcel_compliance,
})


evidence_migration = Path("supabase/migrations/20261231330000_require_verified_service_area_evidence.sql").read_text()
checks.update({
 "approved city compliance requires independently verified uploaded evidence": "e.review_status='verified'" in evidence_migration and "e.check_key=r.key" in evidence_migration and "e.service_city_id=p_city_id" in evidence_migration,
 "evidence reviewers cannot approve their own uploads": "reviewed_by<>uploaded_by" in evidence_migration and "v_evidence.uploaded_by=auth.uid()" in evidence_migration,
 "private compliance evidence is restricted to MFA administrators": "public=false" in evidence_migration and "auth.jwt()->>'aal'" in evidence_migration and "public.admin_users" in evidence_migration,
 "motorcycle parcel compliance snapshot rejects legal and permit waivers": "p_service_mode<>'motorcycle_parcel'" in evidence_migration and "coalesce(" in evidence_migration and "),\n    false\n   ) as complete" in evidence_migration,
 "evidence registration RPC grants the exact text object-name signature": "grant execute on function public.admin_register_service_area_compliance_evidence(uuid,text,text,text,text,text,text,date,date) to authenticated" in evidence_migration and "grant execute on function public.admin_register_service_area_compliance_evidence(uuid,text,text,uuid" not in evidence_migration,
 "readiness snapshot safely compares malformed evidence IDs without UUID cast": "e.id::text=lower(c.checks->r.key->>'evidence_id')" in evidence_migration,
 "dispatch readiness rechecks current insurance and roadworthiness expiry": "e.valid_until is not null" in evidence_migration and "c.checks->r.key->>'valid_until' <= e.valid_until::text" in evidence_migration,
})

failed=[]
for name, ok in checks.items():
 print(("PASS" if ok else "FAIL") + " — " + name)
 if not ok: failed.append(name)
print(f"\n{len(checks)-len(failed)}/{len(checks)} driver activation source checks passed")
sys.exit(bool(failed))
