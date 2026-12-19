import fs from "node:fs";

const html = fs.readFileSync("index.html", "utf8");
const migration = fs.readFileSync(
  "supabase/migrations/20261216190000_dual_workspace_passenger_capabilities.sql",
  "utf8"
);

function requireText(source, value, message) {
  if (!source.includes(value)) throw new Error(message);
}

for (const id of [
  "driverApplicationEntry",
  "driverApplicationEntryForm",
  "driverApplicationEntryMessage",
  "driverDashboard",
  "driverApplication",
  "driverVehicles",
  "driverAvailability",
  "driverOpenBookings",
  "adminApplications",
  "adminDriverDocuments",
  "adminVehicleReviews"
]) {
  requireText(html, 'id="' + id + '"', "Missing driver onboarding or review panel: " + id);
}

requireText(
  html,
  'const applicationEntry = window.timovoAccountRole === "passenger" && !window.timovoAccountCapabilities?.hasDriverRecord;',
  "A passenger without a driver record must be offered the driver application entry point."
);
requireText(
  html,
  'db.from("drivers").insert({',
  "Driver application must create the applicant's driver record."
);
requireText(
  html,
  'verification_status: "pending",\n          is_available: false',
  "New driver applications must start pending and unavailable."
);
requireText(
  html,
  'db.from("vehicles").insert({',
  "Drivers must be able to register a vehicle."
);
requireText(
  html,
  'db.storage.from("driver-documents").upload',
  "Driver identity and licence files must use the private driver-documents bucket."
);
requireText(
  html,
  'db.from("driver_verification_documents").insert({',
  "Driver document uploads must be recorded for administrator review."
);
requireText(
  html,
  'db.storage.from("vehicle-documents").upload',
  "Vehicle documents must use the private vehicle-documents bucket."
);
requireText(
  html,
  'db.from("vehicle_verification_documents").insert({',
  "Vehicle document uploads must be recorded for individual vehicle review."
);
requireText(
  html,
  'beginAdminMfaOperation("driver-document-queue")',
  "Driver document review must require the administrator MFA operation gate."
);
requireText(
  html,
  'beginAdminMfaOperation("vehicle-document-queue")',
  "Vehicle document review must require the administrator MFA operation gate."
);
requireText(html, 'db.rpc("admin_set_driver_verification"', "Admin driver approval/rejection action is missing.");
requireText(html, 'db.rpc("admin_review_vehicle_document"', "Admin vehicle document decision action is missing.");
requireText(html, 'db.rpc("driver_set_availability"', "Driver availability must be changed through the protected database RPC.");
requireText(html, 'db.rpc("driver_submit_fare_offer"', "Driver fare offers must use the protected fare RPC.");

for (const guard of [
  "hasEligibleArrangement",
  "hasArrangementDetails",
  "hasOperatingLocation",
  "approvedVehicleCount > 0",
  "hasApprovedIdentity",
  "hasCurrentLicense"
]) {
  requireText(html, guard, "Driver online eligibility is missing a required check: " + guard);
}
requireText(
  html,
  "Online availability remains locked while your driver verification is pending.",
  "Pending drivers must be told that they cannot go online."
);

requireText(
  migration,
  'CREATE POLICY "Passenger accounts create their own pending bookings"',
  "Dual-workspace migration must add passenger booking access without requiring a driver account."
);
requireText(migration, "customer_id = (SELECT auth.uid())", "Passenger booking ownership must remain enforced.");
requireText(migration, "public.admin_users", "Administrator accounts must remain excluded from passenger capabilities.");
requireText(migration, "driver_has_current_license", "Driver licence eligibility must remain enforced.");
requireText(migration, "vehicle_has_current_documents", "Vehicle document eligibility must remain enforced.");

console.log("TIMOVO driver onboarding, private document submission, admin review and online-eligibility checks passed.");
