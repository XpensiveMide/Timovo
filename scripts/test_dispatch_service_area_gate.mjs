import fs from "node:fs";
import assert from "node:assert/strict";
const root=new URL("../",import.meta.url);
const migration=fs.readFileSync(new URL("supabase/migrations/20261223050128_enforce_city_service_compliance_at_dispatch.sql",root),"utf8");
const report=fs.readFileSync(new URL("docs/market-research-launch-readiness-2026-12-23.md",root),"utf8");
assert.match(migration,/private\.timovo_service_area_compliance_snapshot/);
assert.match(migration,/create trigger timovo_guard_driver_offer_service_area[\s\S]*before insert on public\.driver_offers/i);
assert.match(migration,/create trigger timovo_guard_booking_assignment_service_area[\s\S]*before update of driver_id,vehicle_id,status on public\.bookings/i);
assert.match(migration,/old\.driver_id is not null or new\.driver_id is null/);
assert.match(migration,/all local legal, permit, insurance, safety and support evidence is verified/i);
assert.match(migration,/car_ride/);
assert.match(migration,/motorcycle_parcel/);
assert.match(migration,/revoke all on function private\.timovo_service_area_dispatch_approved\(text,text,text\)\s+from public,anon,authenticated/i);
assert.match(migration,/revoke all on function private\.timovo_guard_driver_offer_service_area\(\)\s+from public,anon,authenticated/i);
assert.match(migration,/revoke all on function private\.timovo_guard_booking_assignment_service_area\(\)\s+from public,anon,authenticated/i);
assert.match(report,/new driver offers and assignments are blocked in every city/i);

const notificationGate=fs.readFileSync(new URL("supabase/migrations/20261231001000_gate_new_booking_notifications_on_service_compliance.sql",root),"utf8");
assert.match(notificationGate,/create or replace function public\.notify_dispatch_ready_drivers_of_new_booking\(\)/i);
assert.match(notificationGate,/private\.timovo_service_area_dispatch_approved\([\s\S]*?new\.city,[\s\S]*?new\.state,[\s\S]*?v_service_mode[\s\S]*?\)/i);
assert.match(notificationGate,/v_service_mode := 'car_ride'/i);
assert.match(notificationGate,/v_service_mode := 'motorcycle_parcel'/i);
assert.match(notificationGate,/if not private\.timovo_service_area_dispatch_approved/i);
assert.match(notificationGate,/revoke all on function public\.notify_dispatch_ready_drivers_of_new_booking\(\)[\s\S]*?from public/i);

assert.match(notificationGate,/if exists \(select 1 from pg_catalog\.pg_roles where rolname=.anon.\)/i);
assert.match(notificationGate,/rolname=.authenticated./i);
assert.match(notificationGate,/exception when others then[\s\S]*?TIMOVO driver booking notifications could not be saved/i);

const offlineOnRevocation=fs.readFileSync(new URL("supabase/migrations/20261231002000_offline_drivers_when_service_compliance_is_revoked.sql",root),"utf8");
assert.match(offlineOnRevocation,/create or replace function private\.timovo_offline_drivers_without_compliant_service/i);
assert.match(offlineOnRevocation,/update public\.drivers d[\s\S]*?set is_available=false/i);
assert.match(offlineOnRevocation,/active_trip\.status in \('accepted','arrived','in_progress'\)/i);
assert.match(offlineOnRevocation,/public\.driver_has_current_license\(d\.id\)/i);
assert.match(offlineOnRevocation,/private\.timovo_service_area_dispatch_approved\(p_city,p_state,'car_ride'\)/i);
assert.match(offlineOnRevocation,/private\.timovo_service_area_dispatch_approved\(p_city,p_state,'motorcycle_parcel'\)/i);
assert.match(offlineOnRevocation,/after insert or update or delete on public\.service_area_compliance/i);
assert.match(offlineOnRevocation,/old\.service_city_id is distinct from new\.service_city_id/i);
assert.match(offlineOnRevocation,/after update of is_active,city,state,country or delete on public\.service_cities/i);
assert.match(offlineOnRevocation,/after update of operating_city,operating_state on public\.drivers/i);
assert.match(offlineOnRevocation,/after update of status on public\.bookings/i);
assert.match(offlineOnRevocation,/old\.status in \('accepted','arrived','in_progress'\)[\s\S]*?new\.status not in \('accepted','arrived','in_progress'\)/i);

console.log("TIMOVO city/service dispatch approval gates passed.");

const pendingVisibility=fs.readFileSync(new URL("supabase/migrations/20270101000600_gate_pending_booking_visibility_on_service_compliance.sql",root),"utf8");
assert.match(pendingVisibility,/create or replace function private\.timovo_can_view_booking\(p_booking_id uuid\)/i);
assert.match(pendingVisibility,/b\.status = 'pending'/i);
assert.match(pendingVisibility,/public\.driver_has_current_license\(d\.id\)/i);
assert.match(pendingVisibility,/public\.vehicle_has_current_documents\(v\.id\)/i);
assert.match(pendingVisibility,/private\.timovo_service_area_dispatch_approved\([\s\S]*?b\.city,[\s\S]*?b\.state,[\s\S]*?'car_ride'/i);
assert.match(pendingVisibility,/private\.timovo_service_area_dispatch_approved\([\s\S]*?b\.city,[\s\S]*?b\.state,[\s\S]*?'motorcycle_parcel'/i);
assert.match(pendingVisibility,/b\.service_type = 'ride'/i);
assert.match(pendingVisibility,/b\.service_type = 'express'/i);
assert.match(pendingVisibility,/pg_catalog\.lower\(pg_catalog\.btrim\(v\.vehicle_type\)\) = 'car'/i);
assert.match(pendingVisibility,/pg_catalog\.lower\(pg_catalog\.btrim\(v\.vehicle_type\)\) = 'motorcycle'/i);

const passengerOfferSummary=fs.readFileSync(new URL("supabase/migrations/20270101000700_gate_passenger_offer_summary_on_service_compliance.sql",root),"utf8");
assert.match(passengerOfferSummary,/create or replace function public\.customer_get_driver_offer_summary/i);
assert.match(passengerOfferSummary,/private\.timovo_service_area_dispatch_approved\(b\.city,b\.state,'car_ride'\)/i);
assert.match(passengerOfferSummary,/private\.timovo_service_area_dispatch_approved\(b\.city,b\.state,'motorcycle_parcel'\)/i);
assert.match(passengerOfferSummary,/b\.service_type='ride'/i);
assert.match(passengerOfferSummary,/b\.service_type='express'/i);
assert.match(passengerOfferSummary,/public\.driver_has_current_license\(d\.id\)/i);
assert.match(passengerOfferSummary,/public\.vehicle_has_current_documents\(v\.id\)/i);
assert.match(passengerOfferSummary,/d\.vehicle_arrangement = ANY\s*\(\s*ARRAY\['own_vehicle','partner_vehicle','rented_leased'\]::text\[\]\s*\)/i);
const vehicleArrangement=fs.readFileSync(new URL("supabase/migrations/20261220103000_reject_blank_driver_vehicle_arrangement.sql",root),"utf8");
assert.match(vehicleArrangement,/v_arrangement NOT IN \('own_vehicle','partner_vehicle','rented_leased','no_vehicle'\)/i);
assert.doesNotMatch(passengerOfferSummary,/ARRAY\[[^\]]*'no_vehicle'[^\]]*\]/i);
assert.match(passengerOfferSummary,/revoke all on function public\.customer_get_driver_offer_summary\(uuid,uuid\) from public,anon/i);

const arrangementDispatchGate=fs.readFileSync(new URL("supabase/migrations/20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql",root),"utf8");
assert.match(arrangementDispatchGate,/create or replace function private\\.timovo_guard_dispatch_vehicle_arrangement\\(\\)/i);
assert.match(arrangementDispatchGate,/new\\.is_available is true/i);
assert.match(arrangementDispatchGate,/new\\.vehicle_arrangement is distinct from all/i);
assert.match(arrangementDispatchGate,/array\\['own_vehicle','partner_vehicle','rented_leased'\\]::text\\[\\]/i);
assert.match(arrangementDispatchGate,/before insert or update of is_available, vehicle_arrangement[\\s\\S]*?on public\\.drivers/i);
assert.match(arrangementDispatchGate,/set is_available = false[\\s\\S]*?vehicle_arrangement is distinct from all/i);
assert.match(arrangementDispatchGate,/active_trip|b\\.status in \\('accepted','arrived','in_progress'\\)/i);
