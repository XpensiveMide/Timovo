import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");


// Booking refreshes must be latest-request-wins. Older network responses may
// never overwrite the current passenger or driver workspace after a refresh
// or account/role switch.
const passengerRefreshStart=html.indexOf("async function loadBookings(){");
const passengerRefreshEnd=html.indexOf("\nasync function verifyReturnedPayment()",passengerRefreshStart);
const passengerRefresh=passengerRefreshStart>=0&&passengerRefreshEnd>passengerRefreshStart
  ?html.slice(passengerRefreshStart,passengerRefreshEnd):"";
for(const token of [
  "const loadId=++latestPassengerBookingsLoad;",
  "const userId=currentUser?.id||null;",
  "loadId===latestPassengerBookingsLoad",
  "currentUser?.id===userId",
  'window.timovoAccountRole==="passenger"',
  "await syncDispatchRealtime();",
  "if(!isCurrentPassengerLoad())return;",
  "await loadBookingsInternal(loadId);"
]){
  if(!passengerRefresh.includes(token))throw new Error("Passenger booking refresh must invalidate older requests and verify account identity after each asynchronous boundary: "+token);
}
const passengerInternalStart=html.indexOf("async function loadBookingsInternal(loadId){");
const passengerInternalEnd=html.indexOf("\nasync function ",passengerInternalStart+10);
const passengerInternal=passengerInternalStart>=0&&passengerInternalEnd>passengerInternalStart
  ?html.slice(passengerInternalStart,passengerInternalEnd):"";
if(!passengerInternal.includes("const isCurrentPassengerLoad=()=>loadId===latestPassengerBookingsLoad")||
   (passengerInternal.match(/if\(!isCurrentPassengerLoad\(\)\)return;/g)||[]).length<5){
  throw new Error("Passenger booking data must be discarded when a newer refresh or account switch makes the request stale.");
}
const driverRefreshStart=html.indexOf("async function loadDriverActiveTrips() {");
const driverRefreshEnd=html.indexOf("\nfunction renderDriverDeliveryPanel(",driverRefreshStart);
const driverRefresh=driverRefreshStart>=0&&driverRefreshEnd>driverRefreshStart
  ?html.slice(driverRefreshStart,driverRefreshEnd):"";
for(const token of [
  "const loadId=++latestDriverActiveTripsLoad;",
  "const driverId=currentUser?.id||null;",
  "loadId===latestDriverActiveTripsLoad",
  "currentUser?.id===driverId",
  'window.timovoAccountRole==="driver"',
  "await loadDriverActiveTripsInternal(loadId,driverId);"
]){
  if(!driverRefresh.includes(token))throw new Error("Driver trip refresh must invalidate older requests and verify the active driver identity: "+token);
}
const driverInternalStart=html.indexOf("async function loadDriverActiveTripsInternal(loadId,driverId)");
const driverInternal=driverInternalStart>=0?html.slice(driverInternalStart,driverInternalStart+20000):"";
if(!driverInternal.includes("const isCurrent=()=>loadId===latestDriverActiveTripsLoad")||
   (driverInternal.match(/!isCurrent\(\)/g)||[]).length<10){
  throw new Error("Driver trip data and cleanup must stop when a newer refresh or account switch makes the request stale.");
}

// Passenger delivery proof must be fetched only after an explicit user action.
// Keep private storage and retry affordances; do not pre-sign links while rendering history.
const proofViewerStart=html.indexOf('proofButton.textContent="View proof image"');
const proofViewerEnd=html.indexOf('timeline.appendChild(proof);',proofViewerStart);
const proofViewer=proofViewerStart>=0&&proofViewerEnd>proofViewerStart?html.slice(proofViewerStart,proofViewerEnd):"";
const proofRequest=proofViewer.indexOf('createSignedUrl(event.proof_object_path,300)');
if(proofViewerStart<0||proofRequest<0||
   proofViewer.indexOf('const loadPrivateProof=async()=>')<0||
   proofViewer.indexOf('proofButton.addEventListener("click",loadPrivateProof)')<proofRequest||
   !proofViewer.includes('proofBusy')||
   !proofViewer.includes('proofButton.textContent="Reload proof image"')||
   !proofViewer.includes('image.remove()')||
   !proofViewer.includes('let proofBusy=false,proofImage=null;')||
   !proofViewer.includes('if(proofImage?.isConnected)proofImage.remove();')||
   !proofViewer.includes('if(!isCurrentPassengerLoad()||!proof.isConnected||!image.isConnected)return;')||
   !proofViewer.includes('proofImage=image;')){
 throw new Error("Passenger proof viewer must request temporary private URLs on demand, prevent duplicate requests, and allow retry after image failure.");
}

// Driver delivery milestones must use accessible in-app confirmation, not browser pop-ups.
const driverDeliveryStart=html.indexOf("function renderDriverDeliveryPanel(");
const driverDeliveryFunctionEnd=html.indexOf("\nfunction ",driverDeliveryStart+10);
const driverDeliveryAsyncEnd=html.indexOf("\nasync function ",driverDeliveryStart+10);
const driverDeliveryEnd=[driverDeliveryFunctionEnd,driverDeliveryAsyncEnd].filter(index=>index>driverDeliveryStart).sort((a,b)=>a-b)[0]??-1;
const driverDelivery=driverDeliveryStart>=0&&driverDeliveryEnd>driverDeliveryStart?html.slice(driverDeliveryStart,driverDeliveryEnd):"";
for(const token of [
 'const confirmationPanel=document.createElement("section")',
 "const showConfirmation=(eventType,label,file=null,requiresNote=false)=>",
 "Confirm delivery and upload proof",
 "aria-live",
 "noteInput.maxLength=500",
 "deliveryUpdateInProgress",
 "Choose a JPEG, PNG or WebP proof image up to 5 MB."
]) {
 if(!driverDelivery.includes(token))throw new Error("Driver delivery confirmation must retain accessible in-app confirmation, bounded notes and upload protections: "+token);
}
if(driverDelivery.includes("window.confirm(")||driverDelivery.includes("window.prompt("))throw new Error("Driver delivery actions must not use browser confirmation or prompt pop-ups.");

// Passenger courier timelines must be fetched only when an individual history is opened.
const passengerHistoryStart=html.indexOf("const courierBookingIds=data.filter");
const passengerHistoryEnd=html.indexOf("const refundByBooking",passengerHistoryStart);
const passengerHistory=passengerHistoryStart>=0&&passengerHistoryEnd>passengerHistoryStart?html.slice(passengerHistoryStart,passengerHistoryEnd):"";
if(passengerHistory.includes("Promise.all(courierBookingIds.map")||passengerHistory.includes("from(\"delivery_tracking_events\")"))throw new Error("Passenger booking refresh must not fetch every courier timeline eagerly.");
if(!html.includes('timelineButton.textContent="View delivery activity"')||
   !html.includes('.eq("booking_id",item.id).order("created_at",{ascending:false}).limit(30)')||
   !html.includes("let timelineRequestInProgress=false,timelineElement=null;")||
   !html.includes("if(timelineElement?.isConnected)timelineElement.remove();")||
   !html.includes("timelineElement=timeline;")||
   !html.includes('timelineButton.textContent="Refresh delivery activity"'))throw new Error("Passenger delivery activity must load on demand, prevent duplicate requests, replace stale timelines on refresh, and retain a per-booking 30-event limit.");
if(!html.includes('proofButton.textContent="Reload proof image"')||!html.includes('createSignedUrl(event.proof_object_path,300)'))throw new Error("Passenger proof images must retain private, on-demand signed-link retry behaviour.");

// Driver courier timelines must be loaded per trip only when the driver opens them.
const driverHistoryStart=html.indexOf("const deliveryIds=");
const driverHistoryEnd=html.indexOf("data.forEach(trip =>",driverHistoryStart);
const driverHistory=driverHistoryStart>=0&&driverHistoryEnd>driverHistoryStart?html.slice(driverHistoryStart,driverHistoryEnd):"";
if(driverHistory.includes("Promise.all(deliveryIds.map")||driverHistory.includes('from("delivery_tracking_events")'))throw new Error("Driver active-trip refresh must not fetch every delivery timeline eagerly.");
if(!driverDelivery.includes('historyButton.textContent="View delivery activity"')||
   !driverDelivery.includes('historyButton.addEventListener("click",loadDeliveryHistory)')||
   !driverDelivery.includes('.eq("booking_id",trip.id).order("created_at",{ascending:false}).limit(30)')||
   !driverDelivery.includes("historyRequestInProgress")||
   !driverDelivery.includes("isCurrent()")||
   !driverDelivery.includes("if(historyElement)historyElement.remove();")||
   !driverDelivery.includes("historyElement=history;")||
   !driverDelivery.includes('historyButton.textContent="Refresh delivery activity";'))throw new Error("Driver delivery activity must load on demand, replace stale timelines on refresh, and retain per-trip limits, duplicate-request protection and stale-account guards.");

// Delivery confirmation must remain available after a failed or uncertain save.
const deliveryAddEventStart=html.indexOf('const addEvent=async(eventType,file=null,note="")=>{');
const deliveryConfirmationStart=html.indexOf('const showConfirmation=(eventType,label,file=null,requiresNote=false)=>{',deliveryAddEventStart);
const deliveryConfirmationEnd=html.indexOf('const action=(eventType,label,needsProof=false)=>{',deliveryConfirmationStart);
const deliveryAddEvent=deliveryAddEventStart>=0&&deliveryConfirmationStart>deliveryAddEventStart?html.slice(deliveryAddEventStart,deliveryConfirmationStart):"";
const deliveryConfirmation=deliveryConfirmationStart>=0&&deliveryConfirmationEnd>deliveryConfirmationStart?html.slice(deliveryConfirmationStart,deliveryConfirmationEnd):"";
if(!deliveryAddEvent.includes("return true;")||!deliveryAddEvent.includes("return false;")||
   !deliveryConfirmation.includes("const saved=await addEvent(eventType,file,note);")||
   !deliveryConfirmation.includes("if(saved){confirmationPanel.hidden=true;")||
   !deliveryConfirmation.includes("else{confirm.disabled=false;cancel.disabled=false;")){
 throw new Error("Delivery confirmation must close only after a confirmed save and remain retryable after failure.");
}

// Mobile layout guardrails: retain the device viewport, stack the public landing
// columns at phone widths, and keep keyboard focus visibly distinguishable.
if (!/<meta\s+name=["']viewport["']\s+content=["']width=device-width,initial-scale=1["']/i.test(html)) {
  throw new Error("The page must declare a device-width viewport for phone rendering.");
}
const phoneLayoutStart = html.indexOf("@media(max-width:820px){");
const phoneLayoutEnd = html.indexOf("\n}", phoneLayoutStart);
const phoneLayout = phoneLayoutStart >= 0 && phoneLayoutEnd > phoneLayoutStart
  ? html.slice(phoneLayoutStart, phoneLayoutEnd)
  : "";
for (const rule of [
  ".timovo-landing-grid{grid-template-columns:minmax(0,1fr)",
  "min-height:0",
  ".timovo-landing-showcase,.timovo-landing-account{min-width:0"
]) {
  if (!phoneLayout.includes(rule) && !html.includes(rule)) {
    throw new Error("Phone layout must preserve a single-column, shrink-safe landing view: " + rule);
  }
}
if (!/:focus-visible\s*\{[^}]*outline:\s*3px/i.test(html)) {
  throw new Error("Keyboard users must receive a visible focus indicator.");
}

// Express and Logistics tracking must remain comfortable and usable on narrow phones.
const deliveryMobileStyleStart=html.indexOf('<style id="timovo-delivery-mobile-ux">');
const deliveryMobileStyleEnd=html.indexOf("</style>",deliveryMobileStyleStart);
const deliveryMobileStyle=deliveryMobileStyleStart>=0&&deliveryMobileStyleEnd>deliveryMobileStyleStart
  ?html.slice(deliveryMobileStyleStart,deliveryMobileStyleEnd):"";
for(const rule of [
  ".timovo-passenger-delivery-progress,.timovo-driver-delivery-panel{min-width:0;max-width:100%;overflow-wrap:anywhere}",
  ".timovo-passenger-delivery-progress ol,.timovo-driver-delivery-panel div{min-width:0;max-width:100%}",
  ".timovo-passenger-delivery-progress img{max-width:100%;height:auto}",
  ".timovo-driver-delivery-panel button{min-height:44px;white-space:normal;line-height:1.35}",
  ".timovo-driver-delivery-panel input[type=file]{max-width:100%}",
  ".timovo-passenger-delivery-progress li,.timovo-driver-delivery-panel small{overflow-wrap:anywhere}"
]) {
  if(!deliveryMobileStyle.includes(rule)) {
    throw new Error("Express and Logistics tracking must retain phone-safe wrapping, image sizing, 44px action targets and bounded file inputs: "+rule);
  }
}
if(!deliveryMobileStyle.includes("@media(max-width:560px)")) {
  throw new Error("Express and Logistics tracking must retain compact phone spacing at narrow viewport widths.");
}
if(!html.includes('image.style.cssText="display:block;width:100%;max-width:280px;max-height:220px;object-fit:contain;')) {
  throw new Error("Passenger proof images must remain constrained to a phone-safe responsive size.");
}

const styleBlocks = [...html.matchAll(/<style\b[^>]*>([\s\S]*?)<\/style>/gi)].map((match) => match[1]);
if (styleBlocks.length === 0) throw new Error("No stylesheet blocks found.");
for (const [index, css] of styleBlocks.entries()) {
  const openingComments = (css.match(/\/\*/g) || []).length;
  const closingComments = (css.match(/\*\//g) || []).length;
  if (openingComments !== closingComments) {
    throw new Error("Unbalanced CSS comments in style block " + (index + 1));
  }
}
for (const damagedCss of ["minmax(0, 243, 106", "readable on phones{font-size", "compact{display:none}"]) {
  if (html.includes(damagedCss)) throw new Error("Damaged dashboard CSS remains: " + damagedCss);
}

if (html.includes('id="timovo-simple-dashboard-navigation"') || html.includes("timovo-driver-shortcuts")) {
  throw new Error("Redundant second driver shortcut navigation remains.");
}
if (html.includes(".timovo-simple-shortcuts")) throw new Error("Unused duplicate shortcut styles remain.");

const driverVehiclesStart=html.indexOf("async function loadDriverVehiclesInternal()");
const driverVehiclesEnd=html.indexOf("\nasync function loadDriverVehicleDocuments()",driverVehiclesStart);
const driverVehicles=html.slice(driverVehiclesStart,driverVehiclesEnd);
if(driverVehiclesStart<0||driverVehiclesEnd<0||
   !driverVehicles.includes('String(b.id||"").localeCompare(String(a.id||""))')||
   !driverVehicles.includes('if(currentUser?.id===editUserId&&window.timovoAccountRole==="driver"&&save.isConnected)')||
   !driverVehicles.includes('v.verification_status==="approved"&&vehicleDocsCurrent(v)')||
   !driverVehicles.includes('current(insurance,true)')||
   !driverVehicles.includes('(!road||current(road,true))')){
  throw new Error("Vehicle readiness must use deterministic latest-document selection, current approved required documents, and account-scoped edit recovery.");
}

const adminDriverQueueStart=html.indexOf("async function loadAdminDriverDocuments(messageBox){");
const adminDriverQueueEnd=html.indexOf("\nasync function loadAdminVehicleReviews",adminDriverQueueStart);
const adminVehicleQueueStart=adminDriverQueueEnd;
const adminVehicleQueueEnd=html.indexOf("\nfunction ",adminVehicleQueueStart+10);
const adminDocumentQueues=html.slice(adminDriverQueueStart,adminVehicleQueueEnd);
if(adminDriverQueueStart<0||adminDriverQueueEnd<0||
   (adminDocumentQueues.match(/String\(a\.id\|\|""\)\.localeCompare\(String\(b\.id\|\|""\)\)/g)||[]).length<2){
  throw new Error("Administrator driver and vehicle document queues must use stable ID tie-breakers after submission time.");
}
if(!html.includes("const adminMfaScopedOperationSequences = new Map();")||
   !html.includes('beginAdminMfaOperation("driver-document-queue")')||
   !html.includes('beginAdminMfaOperation("vehicle-document-queue")')||
   !html.includes("adminMfaScopedOperationSequences.get(operation.scope)===operation.scopeSequence")){
  throw new Error("Administrator document queue refreshes must invalidate stale actions without cancelling unrelated admin work.");
}

const adminDocumentPriorityStart=html.indexOf("function adminDocumentExpiryPriority(doc,allDocs,ownerField){");
const adminDocumentPriorityEnd=html.indexOf("\nfunction adminDocumentExpiryAttention",adminDocumentPriorityStart);
const adminDocumentPriority=html.slice(adminDocumentPriorityStart,adminDocumentPriorityEnd);
const replacementLabelStart=html.indexOf("function documentReplacementLabel(doc,allDocs,ownerField){");
const replacementLabelEnd=html.indexOf("\nlet latestDriverVerificationDocumentRequest",replacementLabelStart);
const replacementLabel=html.slice(replacementLabelStart,replacementLabelEnd);
if(adminDocumentPriorityStart<0||adminDocumentPriorityEnd<0||
   !adminDocumentPriority.includes('String(b.id||"").localeCompare(String(a.id||""))')||
   replacementLabelStart<0||replacementLabelEnd<0||
   !replacementLabel.includes('String(other.id||"").localeCompare(String(doc.id||""))<0')){
  throw new Error("Admin document queue must use the same deterministic submitted-at plus document-ID ordering as driver and database readiness checks.");
}

// Driver document feedback must clearly distinguish review states and offer a deliberate replacement path.
const driverDocumentRendererStart=html.indexOf("async function loadDriverVerificationDocuments(){");
const driverDocumentRendererEnd=html.indexOf("\nlet latestDriverVehicleListRequest",driverDocumentRendererStart);
const driverDocumentRenderer=html.slice(driverDocumentRendererStart,driverDocumentRendererEnd);
for(const token of ["Status: ","waiting for an administrator's review","Administrator's correction note: ","This approved document has expired","Prepare corrected replacement","typeSelect.value=doc.document_type"]) {
 if(!driverDocumentRenderer.includes(token))throw new Error("Driver document status guidance is missing "+token);
}
if(driverDocumentRenderer.includes('db.storage.from("driver-documents").upload'))throw new Error("Viewing a rejected document must never trigger an automatic replacement upload.");

const vehicleDocumentRendererStart=html.indexOf("async function loadDriverVehicleDocuments(){");
const vehicleDocumentRendererEnd=html.indexOf("\\n\\n// Refresh driver information whenever the account refreshes.",vehicleDocumentRendererStart);
const vehicleDocumentRenderer=html.slice(vehicleDocumentRendererStart,vehicleDocumentRendererEnd);
for(const token of ["Status: ","waiting for an administrator's review","Administrator's correction note: ","This approved vehicle document has expired","Prepare corrected replacement","vehicleSelect.value=doc.vehicle_id","typeSelect.value=doc.document_type","order(\"id\",{ascending:false})"]) {
 if(!vehicleDocumentRenderer.includes(token))throw new Error("Driver vehicle document guidance is missing "+token);
}
if(vehicleDocumentRenderer.includes('db.storage.from("vehicle-documents").upload'))throw new Error("Viewing an expired or rejected vehicle document must never trigger an automatic replacement upload.");

const driverFormStart=html.indexOf('document.getElementById("vehicleForm").onsubmit');
const driverFormEnd=html.indexOf("\n  const driverDocuments=await loadDriverVerificationDocuments();",driverFormStart);
const driverForms=html.slice(driverFormStart,driverFormEnd);
if(driverFormStart<0||driverFormEnd<0||
   !driverForms.includes('dashboardIsCurrent()&&currentUser?.id===formUserId&&window.timovoAccountRole==="driver"&&form.isConnected')||
   !driverForms.includes('dashboardIsCurrent()&&currentUser?.id===uploadUserId&&window.timovoAccountRole==="driver"&&documentForm.isConnected')||
   !driverForms.includes('dashboardIsCurrent()&&currentUser?.id===uploadUserId&&window.timovoAccountRole==="driver"&&vehicleDocumentForm.isConnected')){
  throw new Error("Driver vehicle and verification forms must reject stale dashboard sessions and detached form controls.");
}

const driverRequestStart=html.indexOf("async function loadDriverOpenBookingsInternal()");
const driverRequestEnd=html.indexOf("\nfunction statusMessage(",driverRequestStart);
const driverRequestUi=html.slice(driverRequestStart,driverRequestEnd);
if(driverRequestStart<0||driverRequestEnd<0||driverRequestUi.includes("pickupNavigation")||driverRequestUi.includes("destinationNavigation")||!driverRequestUi.includes('fullRoutePreview.textContent="Preview route in Google Maps ↗"')){
  throw new Error("Driver booking cards must offer one clear full-route map action, not three overlapping map links.");
}

for (const id of ["passengerBookingsPanel", "notificationPanel", "safetySupportPanel", "driverDashboard", "adminDashboard", "driverOpenBookings", "driverActiveTrips", "driverCompletedTrips"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing required dashboard element: " + id);
}
for (const label of ["Overview", "Trips", "Drivers", "Passengers", "Safety", "Documents", "More tools"]) {
  if (!html.includes('["' + label + '"') && !(label === "More tools" && html.includes('summary.textContent="More tools"'))) {
    throw new Error("Missing concise dashboard navigation label: " + label);
  }
}
for (const label of ["Book a ride", "My bookings", "Notifications", "Safety & support"]) {
  if (!html.includes('["' + label + '"')) throw new Error("Missing passenger primary action: " + label);
}
for (const label of ["Availability", "Trip requests", "Active trips", "Completed trips"]) {
  if (!html.includes('["' + label + '"')) throw new Error("Missing driver primary action: " + label);
}
// Driver onboarding must distinguish a saved vehicle arrangement from a complete online-ready arrangement.
if(!html.includes("hasRecordedVehicleArrangementDetails") ||
   !html.includes("driver.partner_vehicle_permission === true") ||
   !html.includes("driver.rental_provider || \"\"") ||
   !html.includes("ready: hasRecordedVehicleArrangementDetails") ||
   !html.includes('expiryRequired?doc.valid_until<=localDateString():doc.valid_until<localDateString()')) {
  throw new Error("Driver onboarding checklist must require partner/rental details and report licence expiry consistently with online eligibility.");
}
if(!html.includes("const isApplicantContextCurrent=()=>!!applicantId&&currentUser?.id===applicantId&&window.timovoAccountRole===applicantRole;") ||
   !html.includes("      }finally{\n        if(isApplicantContextCurrent())button.disabled=false;\n      }")){
  throw new Error("Driver application cleanup must not re-enable controls after an account or workspace switch.");
}

if(!html.includes('if(dashboardIsCurrent()&&currentUser?.id===actionUserId&&window.timovoAccountRole==="driver")b.disabled=false;') ||
   !html.includes('if(dashboardIsCurrent()&&currentUser?.id===actionUserId&&window.timovoAccountRole==="driver")button.disabled=false;')){
  throw new Error("Driver onboarding save controls must only be restored in their original dashboard session.");
}

if (!html.includes('className="timovo-role-more-tools"') || !html.includes('className="timovo-role-more-grid"')) {
  throw new Error("Secondary dashboard actions must be grouped in a collapsed More tools section.");
}
for (const obsolete of ["ctControlTowerNav", "ct-menu-toggle", "ct-more-tools", "timovo-account-coming", "driver-visual-banner", "driver-photo-sticker", "driver-visual-copy", "Apply to become a TIMOVO driver"]) {
  if (html.includes(obsolete)) throw new Error("Obsolete hidden or duplicated content remains: " + obsolete);
}

const profilePhotoHandlerStart = html.indexOf('document.getElementById("profilePhoto").addEventListener("change",async event=>{');
const profileSaveHandlerStart = html.indexOf('document.getElementById("saveProfile").addEventListener("click",async()=>{');
const profileSaveHandlerEnd = html.indexOf('\n});\n', profileSaveHandlerStart) + 4;
const profilePhotoHandlerEnd = profileSaveHandlerStart;
const profilePhotoHandler = html.slice(profilePhotoHandlerStart, profilePhotoHandlerEnd);
const profileSaveHandler = html.slice(profileSaveHandlerStart, profileSaveHandlerEnd);
if (profilePhotoHandlerStart < 0 || profileSaveHandlerStart < 0 ||
    !profilePhotoHandler.includes('const uploadId=++latestProfilePhotoUpload;') ||
    !profilePhotoHandler.includes('uploadId===latestProfilePhotoUpload') ||
    !profilePhotoHandler.includes('if(isUploadContextCurrent()){') ||
    !profileSaveHandler.includes('if(isProfileContextCurrent())button.disabled=false;')) {
  throw new Error("Profile photo uploads and profile saves must not update another account's controls after an identity change.");
}
const accountClearStart = html.indexOf("function clearAccountScopedWorkspace()");
const accountClearEnd = html.indexOf("async function loadAdminPassengerSupport", accountClearStart);
const accountClear = html.slice(accountClearStart, accountClearEnd);
if (!accountClear.includes("latestProfilePhotoUpload++") ||
    !accountClear.includes("profilePhotoUploadInProgress=false") ||
    !accountClear.includes('document.getElementById("saveProfile")') ||
    !accountClear.includes('document.getElementById("profilePhoto")')) {
  throw new Error("Account changes must invalidate pending photo uploads and unlock profile controls for the next identity.");
}

if (!html.includes("async function loadAdminPassengerSupport()")) throw new Error("Admin passenger activity loader is missing.");

const driverDashboardStart = html.indexOf("async function loadDriverDashboard()");
const driverDashboardEnd = html.indexOf("async function timovoPublishTripLocation", driverDashboardStart);
const driverDashboardSource = html.slice(driverDashboardStart, driverDashboardEnd);
if (!driverDashboardSource.includes("const clearDriverOperationalPanels=()=>{") ||
    (driverDashboardSource.match(/clearDriverOperationalPanels\(\);/g) || []).length < 2 ||
    !driverDashboardSource.includes("latestDriverActiveTripsLoad++") ||
    !driverDashboardSource.includes("latestDriverOpenBookingsLoad++") ||
    !driverDashboardSource.includes('"driverActiveTrips"') ||
    !driverDashboardSource.includes('"driverCompletedTrips"') ||
    !driverDashboardSource.includes('"driverWeeklyGoals"') ||
    !driverDashboardSource.includes("stopDriverTripLocationWatch()")) {
  throw new Error("Driver operational panels and location sharing must be cleared when driver access cannot be confirmed.");
}

if (!html.includes("async function loadDriverDashboard()")) throw new Error("Driver dashboard loader is missing.");
if (!html.includes("function openPublicBooking()")) throw new Error("Public booking entry point is missing.");
for (const id of ["publicBookRide", "publicApplyDriver", "publicSignIn"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing public landing action: " + id);
}
if (html.includes('["Earn with TIMOVO"') || html.includes('["Communication settings"') || html.includes('["Privacy & account controls"')) {
  throw new Error("Passenger secondary actions duplicate the dedicated recruitment or account settings controls.");
}
if (!html.includes('["Book a ride","Choose a service and enter your journey","booking"]')) throw new Error("Passenger booking must remain the primary dashboard action.");
if (!html.includes("function renderTimovoRoleQuickAccess(role)")) throw new Error("Role-aware quick access renderer is missing.");

const roleActionTargets = [
  "passengerBookingsPanel","notificationPanel","safetySupportPanel","supportCasesPanel",
  "driverAvailability","driverOpenBookings","driverActiveTrips","driverCompletedTrips",
  "driverApplication","driverVehicles","driverWeeklyGoals","driverAiPanel","profilePanel",
  "adminOperationsOverview","adminBookingMonitor","adminApplications","ctPassengers",
  "adminSafetyReports","adminDriverDocuments","ctTracking","ctRecords","ctVendors","ctGrowthAi",
  "adminOverviewCards","timovoSecurityCentre","adminAiPanel"
];
for (const target of roleActionTargets) {
  if (!html.includes('id="' + target + '"') && !html.includes('.id="' + target + '"') && !html.includes('id=\\\"' + target + '\\\"')) {
    throw new Error("Role quick-access destination is missing: " + target);
  }
}
if (!html.includes('if(target==="booking"){openPassengerBooking();return;}')) {
  throw new Error("Passenger quick access must open the real booking flow.");
}
if (!html.includes('grid.replaceChildren();') ||
    !html.includes('document.querySelector("#accountSettingsHub .timovo-role-more-tools")?.remove()')) {
  throw new Error("Role switching must replace old quick-access actions instead of stacking duplicate controls.");
}

const adminClearStart = html.indexOf("function clearAdminPrivatePanels()");
const adminClearEnd = html.indexOf("function clearAccountScopedWorkspace", adminClearStart);
if (adminClearStart < 0 || adminClearEnd < 0) throw new Error("Administrator private-panel cleanup function is missing.");
const adminClear = html.slice(adminClearStart, adminClearEnd);
for (const id of ["adminBookingMonitorList", "adminRefundList", "adminDriverDocuments", "adminVehicleReviews", "adminSafetyReports", "adminServiceAreas", "adminAiThread"]) {
  if (!adminClear.includes('"' + id + '"')) throw new Error("Administrator private content is not cleared on access lock: " + id);
}
for (const id of ["adminBookingSearch", "adminAiPrompt"]) {
  if (!adminClear.includes('"' + id + '"')) throw new Error("Administrator private input is not reset on access lock: " + id);
}
if (!adminClear.includes('adminBookingStatusFilter') || !adminClear.includes('adminAiStatus')) {
  throw new Error("Administrator filters and AI status must reset when privileged access is locked.");
}
if (!adminClear.includes('adminMfaQr') || !adminClear.includes('adminMfaSecret') || !adminClear.includes('adminMfaChallengeCode')) {
  throw new Error("Account transitions must clear rendered MFA QR codes, setup secrets and challenge codes.");
}
if (!adminClear.includes('pendingAdminMfaFactorId=null') || !adminClear.includes('adminMfaSetupBusy=false')) {
  throw new Error("Account transitions must reset in-memory MFA state before another identity is loaded.");
}
const mfaRestartStart = html.indexOf('document.getElementById("adminMfaRestartEnroll")?.addEventListener("click", async () => {');
const mfaRestartEnd = html.indexOf('document.getElementById("adminMfaVerifyEnroll")?.addEventListener("click", async () => {', mfaRestartStart);
if (mfaRestartStart < 0 || mfaRestartEnd < 0) throw new Error("Administrator MFA restart handler is missing.");
const mfaRestart = html.slice(mfaRestartStart, mfaRestartEnd);
if (!mfaRestart.includes('const operation=beginAdminMfaOperation()') || (mfaRestart.match(/isCurrentAdminMfaOperation\(operation\)/g) || []).length < 5) {
  throw new Error("Administrator MFA restart must re-check the original account after asynchronous security operations.");
}
const adminRefundStart = html.indexOf("async function loadAdminRefundQueue()");
const adminRefundEnd = html.indexOf("async function submitAdminTripRefund(", adminRefundStart);
const adminRefund = html.slice(adminRefundStart, adminRefundEnd);
if (adminRefundStart < 0 || adminRefundEnd < 0 ||
    !adminRefund.includes("const operation=beginAdminMfaOperation();") ||
    (adminRefund.match(/isCurrentAdminMfaOperation\(operation\)/g) || []).length < 5) {
  throw new Error("Refund queues and decision actions must remain bound to the initiating administrator identity.");
}
if (!adminRefund.includes("catch(_){") ||
    (adminRefund.match(/finally\{/g) || []).length < 3 ||
    !adminRefund.includes("if(isCurrentAdminMfaOperation(operation)&&isCurrentAdminWorkspace())")) {
  throw new Error("Refund review actions must recover from interrupted requests without leaving controls disabled or updating another admin session.");
}
const refundSubmitStart = html.indexOf("async function submitAdminTripRefund(");
const refundSubmitEnd = html.indexOf("async function loadAdminDashboard(", refundSubmitStart);
const refundSubmit = html.slice(refundSubmitStart, refundSubmitEnd);
if (refundSubmitStart < 0 || refundSubmitEnd < 0 || !refundSubmit.includes("isCurrentAdminMfaOperation(operation)") || (refundSubmit.match(/isCurrentAdminMfaOperation\(operation\)/g) || []).length < 3) {
  throw new Error("Paystack refund submission must stop before or after network work if administrator identity changes.");
}
const driverDocsStart = html.indexOf("async function loadAdminDriverDocuments(");
const driverDocsEnd = html.indexOf("async function loadAdminVehicleReviews(", driverDocsStart);
const driverDocs = html.slice(driverDocsStart, driverDocsEnd);
if (driverDocsStart < 0 || driverDocsEnd < 0 ||
    !driverDocs.includes('const operation=beginAdminMfaOperation("driver-document-queue");') ||
    !driverDocs.includes("isCurrentAdminMfaOperation(operation)") ||
    !driverDocs.includes("view.onclick=async()=>{\n   if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;")) {
  throw new Error("Driver document previews and review actions must remain bound to the initiating administrator identity.");
}
const vehicleReviewsStart = html.indexOf("async function loadAdminVehicleReviews(");
const vehicleReviewsEnd = html.indexOf("async function loadAdminSafetyReports(", vehicleReviewsStart);
const vehicleReviews = html.slice(vehicleReviewsStart, vehicleReviewsEnd);
if (vehicleReviewsStart < 0 || vehicleReviewsEnd < 0 ||
    !vehicleReviews.includes('const operation=beginAdminMfaOperation("vehicle-document-queue");') ||
    (vehicleReviews.match(/isCurrentAdminMfaOperation\(operation\)/g) || []).length < 7) {
  throw new Error("Vehicle previews and approval/rejection actions must remain bound to the initiating administrator identity.");
}
if (!vehicleReviews.includes('The vehicle rejection request was interrupted. Refresh the review queue and verify its status before retrying.') ||
    !vehicleReviews.includes('The private document link request was interrupted. Refresh the vehicle queue and try again.') ||
    !vehicleReviews.includes('finally{if(isCurrentAdminMfaOperation(operation)&&isCurrentAdminWorkspace())view.disabled=false;}')) {
  throw new Error("Vehicle rejection and private document preview actions must recover safely from interrupted requests.");
}
const vehicleDocumentDecision=vehicleReviews.slice(vehicleReviews.indexOf('db.rpc("admin_review_vehicle_document"'),vehicleReviews.indexOf('if(vehicle.verification_status!=="approved")'));
const vehicleApprovalDecision=vehicleReviews.slice(vehicleReviews.indexOf('if(vehicle.verification_status!=="approved")'),vehicleReviews.indexOf('if(vehicle.verification_status!=="rejected")'));
const vehicleRejectionDecision=vehicleReviews.slice(vehicleReviews.indexOf('if(vehicle.verification_status!=="rejected")'));
if(!vehicleDocumentDecision.includes("if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;") ||
   (vehicleDocumentDecision.match(/if\(!isCurrentAdminMfaOperation\(operation\)\|\|!isCurrentAdminWorkspace\(\)\)return;/g)||[]).length<4 ||
   !vehicleApprovalDecision.includes("if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;") ||
   !vehicleApprovalDecision.includes("finally{if(isCurrentAdminMfaOperation(operation)&&isCurrentAdminWorkspace())") ||
   !vehicleRejectionDecision.includes("if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;") ||
   !vehicleRejectionDecision.includes("The vehicle rejection request was interrupted.")){
 throw new Error("Every vehicle document and vehicle decision must recheck administrator identity after confirmation and network work, and recover controls safely.");
}

const tripSafetyStart=html.indexOf("function addTripSafetyReport(");
const tripSafetyEnd=html.indexOf("function requestCancellationReason",tripSafetyStart);
const tripSafety=html.slice(tripSafetyStart,tripSafetyEnd);
if(tripSafetyStart<0||tripSafetyEnd<0||
   !tripSafety.includes("panel.isConnected&&container.isConnected")||
   !tripSafety.includes("submit_trip_safety_report")||
   !tripSafety.includes("if(!isReportCurrent())return;")||
   !tripSafety.includes("Your report history request was interrupted. Refresh the trip to try again.")||
   !tripSafety.includes("contact TIMOVO support before submitting again, to avoid duplicate reports.")||
   !tripSafety.includes("Call Nigeria's emergency number 112 first.")){
 throw new Error("Passenger and driver safety reporting must be tied to the active trip panel, preserve emergency guidance, and recover interrupted report-history requests.");
}

const safetyReportsStart=html.indexOf("async function loadAdminSafetyReports(");
const safetyReportsEnd=html.indexOf("let pendingAdminMfaFactorId",safetyReportsStart);
const safetyReports=html.slice(safetyReportsStart,safetyReportsEnd);
if(safetyReportsStart<0||safetyReportsEnd<0||
   !safetyReports.includes('beginAdminMfaOperation("safety-report-queue")')||
   !safetyReports.includes('The safety-report queue request was interrupted. Refresh and try again.')||
   !safetyReports.includes("const render=()=>{\n  if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;")||
   !safetyReports.includes("if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;")||
   !safetyReports.includes("const isSameAdmin=()=>isCurrentAdminMfaOperation(operation)&&isCurrentAdminWorkspace()")||
   !safetyReports.includes("refresh.onclick=()=>{if(isCurrentAdminMfaOperation(operation)&&isCurrentAdminWorkspace())")||
   !safetyReports.includes("button.onclick=()=>{if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;")){
 throw new Error("Safety report queues and review actions must be scoped to the active administrator queue load.");
}

for (const [name,nextName] of [
  ["loadAdminBookingMonitor","loadAdminPassengerSupport"],
  ["loadAdminPassengerSupport","loadAdminRefundQueue"],
  ["loadAdminOperationsOverview","loadAdminBookingMonitor"]
]) {
  const start=html.indexOf("async function "+name+"(");
  const end=html.indexOf("async function "+nextName+"(",start+1);
  const source=html.slice(start,end);
  if(start<0||end<0||!source.includes("const operation=beginAdminMfaOperation();")||
     !source.includes("isCurrentAdminMfaOperation(operation)")||
     !source.includes("isCurrentAdminWorkspace()")) {
    throw new Error(name+" must not render stale administrator data after an account switch.");
  }
}
if (!html.includes('if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;\n    const term =')) {
  throw new Error("Booking monitor filters must not redraw data from a previous administrator session.");
}
if (!html.includes('if(!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace())return;\n  const q=')) {
  throw new Error("Passenger support search must not redraw data from a previous administrator session.");
}

const adminLoadStart = html.indexOf("async function loadAdminDashboard()");
const adminLoadEnd = html.indexOf("function start()", adminLoadStart);
const adminLoad = html.slice(adminLoadStart, adminLoadEnd);
if (adminLoadStart < 0 || adminLoadEnd < 0 ||
    !adminLoad.includes('if(!isCurrentAdminLoad()||!isCurrentAdminWorkspace())return;') ||
    !adminLoad.includes('admin_set_driver_verification')) {
  throw new Error("Driver approval and private recruitment contact actions must stop after administrator identity changes.");
}
const privacyRecordsStart = html.indexOf("async function loadPlatformRecords(reset=true)");
const privacyRecordsEnd = html.indexOf("function renderPlatformRecords()", privacyRecordsStart);
const privacyRecords = html.slice(privacyRecordsStart, privacyRecordsEnd);
if (privacyRecordsStart < 0 || privacyRecordsEnd < 0 ||
    !privacyRecords.includes("isCurrentAdminMfaOperation(operation)") ||
    !privacyRecords.includes("isCurrentAdminWorkspace()")) {
  throw new Error("Administrator privacy records must not render after the privileged workspace is revoked.");
}
if (!html.includes('PRIVACY REQUEST · "+nextStatus.replaceAll("_"," ").toUpperCase()')) {
  throw new Error("Privacy request review controls are missing from the administrator workspace.");
}
const serviceAreasStart = html.indexOf("async function loadAdminServiceAreas(");
const serviceAreasEnd = html.indexOf("function requestInlineAdminRejection(", serviceAreasStart);
const serviceAreas = html.slice(serviceAreasStart, serviceAreasEnd);
if (serviceAreasStart < 0 || serviceAreasEnd < 0 || !serviceAreas.includes("const isSameAdmin=()=>isCurrentAdminMfaOperation(operation)&&isCurrentAdminWorkspace();") || !serviceAreas.includes("if(!isSameAdmin())return;")) {
  throw new Error("Service-area changes must stop updating the page after administrator identity changes.");
}
const mfaStart = html.indexOf("async function startAdminMfaEnrollment()");
const mfaEnd = html.indexOf("async function prepareAdminMfa(", mfaStart);
const mfaEnrollment = html.slice(mfaStart, mfaEnd);
if (mfaStart < 0 || mfaEnd < 0 || !mfaEnrollment.includes("if(isCurrentAdminMfaOperation(operation)){") || !mfaEnrollment.includes("adminMfaSetupBusy = false;")) {
  throw new Error("An old MFA enrollment request must not reset the busy state of a newer administrator session.");
}
const safetyStart = html.indexOf("async function loadAdminSafetyReports(");
const safetyEnd = html.indexOf("let pendingAdminMfaFactorId", safetyStart);
const safetyQueue = html.slice(safetyStart, safetyEnd);
if (safetyStart < 0 || safetyEnd < 0 || !safetyQueue.includes("const expectedAdminUserId=currentUser?.id||null;") || !safetyQueue.includes("if(!isSameAdmin())return;")) {
  throw new Error("Confidential safety-report decisions must stop after the reviewing administrator account changes.");
}
if (!safetyQueue.includes("const safeReports=Array.isArray(reports)?reports:[];")) {
  throw new Error("Safety report rendering must safely handle an empty or unavailable result set.");
}
if (!html.includes("Finish or safely hand off your active trip before switching to the passenger workspace.")) {
  throw new Error("Driver workspace switching must be blocked while an assigned trip is active.");
}
if (!html.includes('.in("status",["accepted","arrived","in_progress"]).limit(1)')) {
  throw new Error("Workspace switching must verify active driver trips before leaving.");
}
if (!html.includes("clearAccountScopedWorkspace();")) {
  throw new Error("Workspace switching must clear stale role-specific rendered data before reloading.");
}
const workspaceCleanupStart=html.indexOf("function clearAccountScopedWorkspace()");
const workspaceCleanupEnd=html.indexOf("async function loadAdminPassengerSupport()",workspaceCleanupStart);
const workspaceCleanup=html.slice(workspaceCleanupStart,workspaceCleanupEnd);
for(const panelId of ["supportCasesPanel","driverAiPanel","safetySupportPanel","trustedContactsCard","notificationPanel","profilePanel"]){
  if(!workspaceCleanup.includes('"'+panelId+'"')){
    throw new Error("Account transitions must hide the previously opened private panel: "+panelId+".");
  }
}
if(!workspaceCleanup.includes("timovoAiRequestSequence.passenger++")||
   !workspaceCleanup.includes("timovoAiRequestSequence.driver++")||
   !workspaceCleanup.includes("timovoAiRequestSequence.admin++")||
   !workspaceCleanup.includes('"passengerAiThread","driverAiThread","adminAiThread"')||
   !workspaceCleanup.includes('"passengerAiPrompt","driverAiPrompt","adminAiPrompt"')||
   !workspaceCleanup.includes('"passengerAiSend","driverAiSend","adminAiSend"')){
  throw new Error("Account transitions must invalidate and clear every passenger, driver and administrator AI conversation and prompt.");
}
const aiHandlerStart=html.indexOf("async function sendTimovoAssistantMessage(");
const aiHandlerEnd=html.indexOf('\ndocument.addEventListener("click",event=>',aiHandlerStart);
const aiHandler=html.slice(aiHandlerStart,aiHandlerEnd);
if(aiHandlerStart<0||aiHandlerEnd<0||
   !aiHandler.includes("const isCurrentRequest=()")||
   !aiHandler.includes("if(!isCurrentRequest())return;")||
   !aiHandler.includes("if(isCurrentRequest())button.disabled=false;")){
  throw new Error("Private AI replies must be tied to the same signed-in account and role across every async boundary.");
}
if (!html.includes("if(driverPresenceWatchId!==null)await timovoStopDriverPresence();")) {
  throw new Error("Leaving the driver workspace must stop online-presence location sharing.");
}
if (!html.includes("adminDashboardLoadSequence++;")) {
  throw new Error("Account transitions must invalidate in-flight administrator dashboard reads.");
}
if (!html.includes("clearAdminPrivatePanels();")) {
  throw new Error("Account transitions must clear previously rendered administrator records.");
}
if (!html.includes('adminDashboard.classList.remove("admin-authorized","admin-mfa-gate")')) {
  throw new Error("Account transitions must revoke the previous administrator visual authorization state.");
}
const rejectionHelperStart = html.indexOf("function requestInlineAdminRejection(");
const rejectionHelperEnd = html.indexOf("async function loadAdminDriverDocuments(", rejectionHelperStart);
const rejectionHelper = html.slice(rejectionHelperStart, rejectionHelperEnd);
if (rejectionHelperStart < 0 || rejectionHelperEnd < 0 ||
    !rejectionHelper.includes('status.setAttribute("aria-live","polite")') ||
    !rejectionHelper.includes("catch(_){") ||
    !rejectionHelper.includes("editor.isConnected&&isCurrentAdminWorkspace()")) {
  throw new Error("Inline administrator rejection submissions must recover from interrupted requests without updating a revoked workspace.");
}
const passengerBookingStart=html.indexOf("async function loadBookingsInternal(loadId){");
const passengerBookingEnd=html.indexOf("\nasync function loadBookings(",passengerBookingStart);
const passengerBookingUi=html.slice(passengerBookingStart,passengerBookingEnd);
if(passengerBookingStart<0||passengerBookingEnd<0||passengerBookingUi.includes("const progressNote=")||!passengerBookingUi.includes("const passengerStatusGuidance=")||!passengerBookingUi.includes("const stepList=document.createElement(\"ol\");")) {
  throw new Error("Passenger booking cards should show one status explanation alongside the journey progress timeline.");
}
const driverRequestTitle=driverRequestUi.slice(driverRequestUi.indexOf("const title = document.createElement(\"strong\");"),driverRequestUi.indexOf("const route = document.createElement(\"div\");"));
if(!driverRequestTitle.includes('title.textContent = (job.service_type || "BOOKING").toUpperCase() + " · REQUEST";')) {
  throw new Error("Driver request cards should not repeat the city in both the title and route.");
}
if(driverRequestUi.includes("NEW REQUEST")||!driverRequestUi.includes('fareNote.textContent = "Set your final fare. The passenger chooses; the trip is assigned only after acceptance.";')) {
  throw new Error("Driver request cards should avoid redundant freshness badges and use concise fare guidance.");
}
const tripChatStart=html.indexOf("function renderTripChat(container,bookingId){");
const tripChatEnd=html.indexOf("\nasync function startTripPayment(",tripChatStart+20);
const tripChatUi=html.slice(tripChatStart,tripChatEnd);
if(!tripChatUi.includes("const renderedChatMessageIds=new Set();")||!tripChatUi.includes("renderedChatMessageIds.has(item.id)")||tripChatUi.includes('list.innerHTML=""')){
  throw new Error("Trip chat refresh must preserve existing message nodes and append only new messages.");
}
if(tripChatStart<0||tripChatEnd<0||!tripChatUi.includes('list.setAttribute("role","log");')||!tripChatUi.includes('list.setAttribute("aria-live","polite");')||!tripChatUi.includes('list.setAttribute("aria-relevant","additions");')||!tripChatUi.includes('list.setAttribute("aria-atomic","false");')){
  throw new Error("Trip chat should announce new messages without repeatedly reading the entire conversation.");
}
for(const id of ["bookingMessage","driverMessage"]){
  const statusMarkup=html.match(new RegExp('<div id="'+id+'" class="status"[^>]*>'));
  if(!statusMarkup||!statusMarkup[0].includes('role="status"')||!statusMarkup[0].includes('aria-live="polite"')||!statusMarkup[0].includes('aria-atomic="true"')){
    throw new Error(id+" must announce changing trip status messages to assistive technology.");
  }
}
const liveAvailabilityStart=html.indexOf('<script id="timovo-live-availability-script">');
const liveAvailabilityEnd=html.indexOf("</script>",liveAvailabilityStart);
const liveAvailability=html.slice(liveAvailabilityStart,liveAvailabilityEnd);
if(liveAvailabilityStart<0||liveAvailabilityEnd<0||
   !liveAvailability.includes("liveSession=0")||
   !liveAvailability.includes("const session=liveSession,passengerId=currentUser?.id;")||
   !liveAvailability.includes('session===liveSession&&!!passengerId&&currentUser?.id===passengerId&&window.timovoAccountRole==="passenger"')||
   !liveAvailability.includes("if(!isCurrent())return;")||
   !liveAvailability.includes("active=false;liveSession++;")||
   !liveAvailability.includes("if(active&&session!==liveSession&&currentUser&&window.timovoAccountRole==="+"\"passenger\""+")refresh();")) {
  throw new Error("Passenger live-driver refreshes must ignore stale results after the panel closes or the account/workspace changes, and restart promptly on a new session.");
}
if(!liveAvailability.includes("for(const marker of driverMarkers.values())map.removeLayer(marker);")||
   !liveAvailability.includes("driverMarkers.clear();")) {
  throw new Error("Passenger live-driver map markers must be cleared when live availability is stopped.");
}
const liveFailureHandler=liveAvailability.slice(liveAvailability.indexOf("}catch(error){"),liveAvailability.indexOf("}finally{"));
if(!liveFailureHandler.includes("for(const marker of driverMarkers.values()){if(map)map.removeLayer(marker);}")||
   !liveFailureHandler.includes("driverMarkers.clear();")||
   !liveFailureHandler.includes("renderDrivers([]);")||
   !liveFailureHandler.includes('updated.textContent="Availability not verified"')) {
  throw new Error("A failed passenger live-availability refresh must remove stale driver markers and cards instead of presenting old locations as live.");
}
// Every role shortcut must resolve to a real destination. These controls are
// generated dynamically, so a missing target would otherwise fail silently
// only after a signed-in user taps it on a phone.
const roleShortcutTargets = [
  "passengerBookingsPanel", "notificationPanel", "safetySupportPanel",
  "driverAvailability", "driverOpenBookings", "driverActiveTrips",
  "driverCompletedTrips", "driverApplication", "driverVehicles",
  "driverWeeklyGoals", "driverAiPanel", "adminOperationsOverview",
  "adminBookingMonitor", "adminApplications", "ctPassengers",
  "adminSafetyReports", "adminDriverDocuments", "ctTracking", "ctRecords",
  "ctVendors", "ctGrowthAi", "adminOverviewCards", "timovoSecurityCentre", "adminAiPanel",
  "supportCasesPanel", "profilePanel"
];
for (const target of roleShortcutTargets) {
  if (!html.includes('id="' + target + '"')) {
    throw new Error("Role dashboard shortcut points to a missing destination: " + target);
  }
}
const roleQuickAccessStart = html.indexOf("function renderTimovoRoleQuickAccess(role){");
const roleQuickAccessEnd = html.indexOf("\nfunction moveTimovoRolePanelsIntoAccount()", roleQuickAccessStart);
const roleQuickAccess = html.slice(roleQuickAccessStart, roleQuickAccessEnd);
if (roleQuickAccessStart < 0 || roleQuickAccessEnd < 0 ||
    !roleQuickAccess.includes('if(target==="booking"){openPassengerBooking();return;}') ||
    !roleQuickAccess.includes('if(role==="admin"&&document.getElementById("adminDashboard")?.classList.contains("admin-mfa-gate"))')) {
  throw new Error("Role shortcuts must retain their special booking entry and administrator MFA gate.");
}
const adminGatePosition=roleQuickAccess.indexOf('if(role==="admin"&&document.getElementById("adminDashboard")?.classList.contains("admin-mfa-gate"))');
for(const specialTarget of ['if(target==="safetySupportPanel")','if(target==="supportCasesPanel")','if(["profilePanel","privacyControlsPanel","communicationSettingsPanel"].includes(target))']){
  if(adminGatePosition<0||roleQuickAccess.indexOf(specialTarget)<0||adminGatePosition>roleQuickAccess.indexOf(specialTarget)){
    throw new Error("Administrator two-step verification must run before every special-case shortcut action.");
  }
}

const workspaceSwitchStart=html.indexOf("async function switchTimovoWorkspace(workspace){");
const workspaceSwitchEnd=html.indexOf("\nfunction renderTimovoRoleQuickAccess(role)",workspaceSwitchStart);
const workspaceSwitch=html.slice(workspaceSwitchStart,workspaceSwitchEnd);
if(workspaceSwitchStart<0||workspaceSwitchEnd<0||
   !workspaceSwitch.includes('if(activeTripsError||!Array.isArray(activeTrips))')||
   !workspaceSwitch.includes('if(activeTrips.length){')||
   workspaceSwitch.indexOf('if(activeTripsError||!Array.isArray(activeTrips))')>workspaceSwitch.indexOf('clearAccountScopedWorkspace();')){
  throw new Error("Driver workspace switching must fail closed unless the active-trip check returns a confirmed array with no active journeys.");
}
if(!workspaceSwitch.includes('driverPresenceWatchId!==null||driverPresenceHeartbeatId!==null||driverPresenceUserEnabled')||
   !workspaceSwitch.includes('const presenceCleared=await timovoStopDriverPresence();')||
   !workspaceSwitch.includes('if(!presenceCleared){')||
   !workspaceSwitch.includes('stopDriverTripLocationWatch();')||
   !html.includes('return !!ownerUserId&&!clearFailed;')){
  throw new Error("Leaving the driver workspace must confirm server-side presence cleanup and block the switch if clearing the last location fails.");
}


const profilePhotoLabel=html.slice(html.indexOf('id="profilePanel"'),html.indexOf('id="communicationSettingsPanel"'));
if(!profilePhotoLabel.includes('for="profilePhoto"')||
   !profilePhotoLabel.includes('JPG, PNG, WEBP or iPhone HEIC/HEIF')||
   !profilePhotoLabel.includes('role="status" aria-live="polite" aria-atomic="true"')){
  throw new Error("Profile photo guidance must name supported iPhone formats, and save feedback must be announced accessibly.");
}

const profilePhotoInput=profilePhotoLabel.match(/<input\b[^>]*id="profilePhoto"[^>]*>/i)?.[0]||"";
for(const mime of ["image/jpeg","image/png","image/webp","image/heic","image/heif"]){
  if(!profilePhotoInput.includes(mime)) throw new Error("The iPhone profile photo picker must accept "+mime+".");
}
if(!profilePhotoInput.includes('type="file"')) throw new Error("Profile photo selection must remain a native file picker.");


console.log("TIMOVO dashboard cleanup and status accessibility checks passed; core actions remain available and secondary tools are collapsed.");


{

if (html.includes('id="publicOpenTimovoAi"') || html.includes('id="publicSmartBookingPanel"')) {
  throw new Error("No AI assistant may appear on the public TIMOVO website.");
}
if (!html.includes('id="publicBookRide"') || !html.includes('id="publicApplyDriver"') || !html.includes('id="publicSignIn"')) {
  throw new Error("The public homepage must expose Book a ride, Apply to become a driver, and a discreet Sign in link.");
}
if (!html.includes('function openPublicAccount(intent="login")')) throw new Error("Public calls to action must open the correct sign-in or driver application flow.");

// TIMOVO AI must be private to its matching dashboard; the public website has no AI widget.
if (html.includes('id="driverPublicAiSend"') || html.includes('id="driverPublicAiThread"') || html.includes('data-driver-question')) {
  throw new Error("The public website must not expose a Driver AI assistant.");
}
const passengerAiStart = html.indexOf('id="passengerAiPanel"');
const passengerDashboardStart = html.indexOf('id="passengerBookingsPanel"');
const passengerDashboardEnd = html.indexOf('id="supportCasesPanel"', passengerDashboardStart);
if (passengerAiStart < passengerDashboardStart || passengerAiStart > passengerDashboardEnd || !html.includes('["passengerBookingsPanel","passengerAiPanel","driverApplicationEntry","driverDashboard","adminDashboard"]')) throw new Error("Passenger AI must be moved into the passenger dashboard workspace.");
if (!html.includes('["Passenger AI","Private help with bookings, journeys and safety","passengerAiPanel"]') || !html.includes('["Driver AI","Private guidance for safe and professional service","driverAiPanel"]') || !html.includes('["Admin AI","Private operational planning and platform guidance","adminAiPanel"]')) throw new Error("Each dashboard must provide a primary AI entry point.");
const driverAiStart = html.indexOf('id="driverAiPanel"');
const aiDriverDashboardStart = html.indexOf('id="driverDashboard"');
const driverDashboardEnd = html.indexOf('moveTimovoRolePanelsIntoAccount()', aiDriverDashboardStart);
if (driverAiStart < aiDriverDashboardStart || driverAiStart > driverDashboardEnd) throw new Error("Driver AI must live inside the driver dashboard.");
const adminAiStart = html.indexOf('id="adminAiPanel"');
const aiAdminDashboardStart = html.indexOf('id="adminDashboard"');
const adminDashboardEnd = html.indexOf('async function loadAdminDashboard', aiAdminDashboardStart);
if (adminAiStart < aiAdminDashboardStart || adminAiStart > adminDashboardEnd) throw new Error("Admin AI must live inside the administrator dashboard.");


// Growth AI is an administrator-only campaign drafting workspace. It must not
// publish, message contacts, or spend advertising money from the draft composer.
for (const id of ["ctGrowthAi","growthAiAudience","growthAiChannel","growthAiLocation","growthAiGoal","growthAiBrief","growthAiGenerate","growthAiThread","growthAiStatus","growthAiPipeline","growthContactForm","growthContactList"]) {
  if (!html.includes('id="' + id + '"') && !html.includes('.id="' + id + '"')) {
    throw new Error("TIMOVO Growth AI is missing its campaign control: " + id);
  }
}
if (!html.includes('["Growth AI","Prepare campaigns and partner outreach drafts","ctGrowthAi"]') ||
    !html.includes('void sendTimovoAssistantMessage("admin","growthAiPrompt","growthAiThread","growthAiStatus","growthAiGenerate")') ||
    !html.includes("if(!isCurrentAdminWorkspace()||!root.classList.contains(\"admin-authorized\"))")) {
  throw new Error("Growth AI must use the MFA-protected Admin AI endpoint and remain inside the authorised Control Tower.");
}
if (!html.includes("Nothing is published, sent to contacts or paid for from this workspace.") ||
    !html.includes("messages must only go to people who opted in") ||
    !html.includes("do not claim live rides")) {
  throw new Error("Growth AI must clearly enforce draft-only, consent-based outreach and honest service-availability claims.");
}
const adminCleanupStart=html.indexOf("function clearAdminPrivatePanels()");
const adminCleanupEnd=html.indexOf("function clearAccountScopedWorkspace",adminCleanupStart);
const adminCleanup=html.slice(adminCleanupStart,adminCleanupEnd);
if(!adminCleanup.includes('"growthAiThread"')||!adminCleanup.includes('"growthAiPrompt"')||!adminCleanup.includes('"growthAiBrief"')||!adminCleanup.includes('getElementById("growthAiStatus")')) {
  throw new Error("Growth AI drafts and campaign inputs must be cleared when administrator access is revoked.");
}

// The partner pipeline must be MFA-protected, record permission evidence, and never send outreach.
for (const required of [
 'db.rpc("admin_list_growth_contacts"',
 'db.rpc("admin_create_growth_contact"',
 'db.rpc("admin_update_growth_contact"',
 'explicit_opt_in',
 'published_business_enquiry',
 'No message was sent.',
 'if(!isCurrentAdminWorkspace()||!root.classList.contains("admin-authorized"))'
]) {
 if(!html.includes(required))throw new Error("Growth contact pipeline is missing a security or workflow requirement: "+required);
}
if(!html.includes('growthForm.querySelectorAll("input,select,textarea")')||
   !adminCleanup.includes('"growthContactList"')||
   !adminCleanup.includes('getElementById("growthAiStatus")')) {
 throw new Error("Growth pipeline private data and form values must be cleared when admin access is revoked.");
}
const migration=fs.readFileSync("supabase/migrations/20261218020000_add_admin_growth_contact_pipeline.sql","utf8");
for(const required of [
 'alter table public.growth_contacts enable row level security',
 'alter table public.growth_contact_audit enable row level security',
 'perform public.assert_admin_mfa()',
 'public.admin_users',
 'explicit_opt_in',
 'published_business_enquiry',
 'suppressed',
 'create table if not exists public.growth_contact_audit',
 'revoke all on function public.admin_create_growth_contact',
 'grant execute on function public.admin_create_growth_contact'
]) if(!migration.includes(required))throw new Error("Growth pipeline migration is missing a required security or consent control: "+required);
if(/grant\s+(select|insert|update|delete|all)\s+on\s+public\.growth_contacts\s+to\s+(anon|authenticated)/i.test(migration))throw new Error("Growth contacts must not have direct table grants.");
if(!migration.includes("limit greatest(1,least(coalesce(p_limit,100),200))"))throw new Error("Growth pipeline reads must enforce a bounded result limit.");
if(!migration.includes("from (\n  select * from public.growth_contacts"))throw new Error("Growth pipeline result limit must be applied before JSON aggregation.");
if(/sendGrowthCampaign|publishGrowthCampaign|bulkMessageGrowthContacts/.test(html))throw new Error("The draft-only partner pipeline must not expose a campaign publishing or bulk messaging action.");
// Public recruitment and partnership interest must use existing authenticated workflows.
if(!html.includes('id="publicApplyDriver"')||!html.includes('openPublicAccount("driver")')&&!html.includes("openPublicAccount('driver')")) throw new Error("Public driver application entry point is missing.");
if(!html.includes('id="publicPartnerEnquiry"')||!html.includes("openPublicAccount('partnership')")||!html.includes('timovo_partnership_enquiry_intent')||!html.includes('value="partnership"')||!html.includes('customer_open_support_case')) throw new Error("Public partnership enquiry must route through authenticated support.");
if(!html.includes("resumePartnershipEnquiry")||!html.includes("await openSupportCases()")) throw new Error("Partnership intent must resume after signup.");
const partnershipMigration=fs.readFileSync("supabase/migrations/20261218030000_add_partnership_support_category.sql","utf8");
if(!partnershipMigration.includes("alter table public.support_cases add constraint support_cases_category_check")||
   !partnershipMigration.includes("'partnership'")||
   partnershipMigration.includes("to anon")) {
 throw new Error("Business partnership enquiries must extend the authenticated support workflow without opening anonymous contact access.");
}
const growthAnalyticsMigration=fs.readFileSync("supabase/migrations/20261218040000_add_admin_growth_analytics.sql","utf8");
if(!growthAnalyticsMigration.includes("public.admin_get_growth_analytics")||
   !growthAnalyticsMigration.includes("perform public.assert_admin_mfa()")||
   !growthAnalyticsMigration.includes("public.admin_users")||
   !growthAnalyticsMigration.includes("revoke all on function public.admin_get_growth_analytics() from public, anon")||
   !growthAnalyticsMigration.includes("grant execute on function public.admin_get_growth_analytics() to authenticated")||
   growthAnalyticsMigration.includes("email")||growthAnalyticsMigration.includes("phone")) {
 throw new Error("Growth analytics must be an MFA-checked aggregate RPC without exposing contact details.");
}
for(const id of ["growthAiAnalytics","growthAnalyticsStatus","growthAnalyticsCards","growthAnalyticsBreakdowns"]) {
 if(!html.includes('id="'+id+'"')&&!html.includes('.id="'+id+'"')) throw new Error("Growth analytics UI is missing "+id);
}
if(!html.includes('db.rpc("admin_get_growth_analytics")')||
   !html.includes('window.timovoLoadGrowthAnalytics')||
   !html.includes('await window.timovoLoadGrowthAnalytics()')||
   !html.includes('"growthAnalyticsCards","growthAnalyticsBreakdowns"')) {
 throw new Error("Growth analytics must load only in the protected admin workspace and clear on lockout.");
}
// Driver recruitment workspace includes aggregated state triage without exposing applicant contact details.
for(const token of ["Recruitment progress by state","renderStateRecruitmentProgress","Pending over 7 days","adminDriverStateFilter","adminDriverSearch","Open secure contact & follow-up","Contact history"]) {
 if(!html.includes(token))throw new Error("Driver recruitment workspace is missing "+token);
}
if(!html.includes('button.disabled=true;')||!html.includes('aria-label","Filter driver applications for "+state')) {
 throw new Error("Applicants without a recorded state must not create a misleading state filter.");
}
if(!html.includes('admin_get_driver_recruitment_contact')||!html.includes('driver_recruitment_followups')) {
 throw new Error("Recruitment contact and follow-up history must remain on the existing secure admin workflow.");
}
// The shared AI endpoint must enforce dashboard membership server-side on every request.
const aiEndpoint = fs.readFileSync("functions/api/ai/chat.js", "utf8");
if (!aiEndpoint.includes('if (!accessToken) return json({ error: "Sign in to your authorised TIMOVO dashboard to use its assistant." }, 401, url.origin);')) {
  throw new Error("Every TIMOVO AI mode must require an authenticated session.");
}
if (aiEndpoint.includes("driver_public") || aiEndpoint.includes("CF-Connecting-IP") || aiEndpoint.includes('rateKey = "public-')) {
  throw new Error("Unauthenticated public AI access must be removed.");
}
if (!aiEndpoint.includes('if (mode === "passenger" || mode === "booking")') ||
    !aiEndpoint.includes('if (mode === "driver")') ||
    !aiEndpoint.includes('if (mode === "admin")') ||
    !aiEndpoint.includes('claims.aal !== "aal2"') ||
    !aiEndpoint.includes('/rest/v1/admin_users') ||
    !aiEndpoint.includes('/rest/v1/drivers')) {
  throw new Error("Passenger, driver and administrator AI modes must retain independent server-side role checks.");
}

if (!aiEndpoint.includes('if (!mode) return json({ error: "Choose an authorised TIMOVO dashboard assistant." }, 400, url.origin);')) throw new Error("Unknown AI modes must be rejected rather than falling back to another role.");
if (!aiEndpoint.includes('timovo_get_my_workspace_access') || !aiEndpoint.includes('workspaceAccess.passenger_allowed !== true') || !aiEndpoint.includes('claims.aal !== "aal2"')) throw new Error("Passenger AI must require a server-confirmed approved passenger workspace; admin AI must retain MFA.");

}

for(const token of ['id="accountSessionSecurity"','id="signOutAllSessionsButton"','signOutAllSessions()','db.auth.signOut({scope:"global"})','window.confirm("Sign out of TIMOVO on every device']) {
 if(!html.includes(token))throw new Error("Account-wide session security control is missing "+token);
}
const authSecurityFeedMigration=fs.readFileSync("supabase/migrations/20261218070000_add_admin_auth_security_event_feed.sql","utf8").toLowerCase();
for(const token of ["admin_list_auth_security_events","public.assert_admin_mfa()","auth.audit_log_entries","interval '30 days'","revoke all on function","from public, anon","to authenticated"]) {
 if(!authSecurityFeedMigration.includes(token))throw new Error("Authentication security event feed migration is missing required MFA, scope or permission guard: "+token);
}
if(!authSecurityFeedMigration.includes("security definer") || !authSecurityFeedMigration.includes("set search_path=''"))throw new Error("Authentication audit feed must use a locked search path and guarded server-side execution.");
for(const forbidden of ["ip_address","actor_id","actor_username","raw_payload"]) {
 if(authSecurityFeedMigration.includes(forbidden))throw new Error("Authentication audit feed must not expose private identity or network fields: "+forbidden);
}
for(const token of ['id="refreshAdminAuthSecurityEvents"','id="adminAuthSecurityEventsStatus"','id="adminAuthSecurityEventsList"','db.rpc("admin_list_auth_security_events"','await loadAdminAuthSecurityEvents()']) {
 if(!html.includes(token))throw new Error("Administrator authentication activity panel is missing "+token);
}
if(authSecurityFeedMigration.includes("->>'email'") || authSecurityFeedMigration.includes("->>'actor_id'") || authSecurityFeedMigration.includes("a.ip_address")) {
 throw new Error("Authentication audit feed must not select private identity or network fields.");
}
const authSecurityLoaderStart=html.indexOf("async function loadAdminAuthSecurityEvents()");
const authSecurityLoaderEnd=html.indexOf("\nasync function loadAdminServiceAreas",authSecurityLoaderStart);
const authSecurityLoader=authSecurityLoaderStart>=0&&authSecurityLoaderEnd>authSecurityLoaderStart?html.slice(authSecurityLoaderStart,authSecurityLoaderEnd):"";
for(const token of ["isCurrentAdminWorkspace()","beginAdminMfaOperation()","isCurrentAdminMfaOperation(operation)","list.replaceChildren()","finally{"]) {
 if(!authSecurityLoader.includes(token))throw new Error("Authentication activity loader must remain admin/MFA scoped and clear stale data: "+token);
}
if(!authSecurityLoader.includes('timeZone:"Africa/Lagos"'))throw new Error("Authentication activity timestamps must display in Nigeria local time.");
const applicationSecurityMigration=fs.readFileSync("supabase/migrations/20261218080000_add_application_security_event_monitoring.sql","utf8").toLowerCase();
for(const token of ["private.timovo_security_events","private.capture_timovo_security_event()","public.admin_list_application_security_events","public.assert_admin_mfa()","enable row level security","revoke all on table private.timovo_security_events","revoke all on function private.capture_timovo_security_event()","revoke all on function public.admin_list_application_security_events","from public,anon,authenticated","to authenticated","interval '15 minutes'","interval '5 minutes'","interval '24 hours'","booking_cancelled","driver_offer_created","refund_requested","vehicle_review_decided"]) {
 if(!applicationSecurityMigration.includes(token))throw new Error("Application security monitoring migration is missing a required event, privacy or permission guard: "+token);
}
for(const forbidden of ["pickup","destination","plate_number","passenger_reason","admin_note","ip_address","email"]) {
 if(applicationSecurityMigration.includes(forbidden))throw new Error("Application security event storage must not copy sensitive trip, document or contact details: "+forbidden);
}
for(const token of ['id="refreshAdminApplicationSecurityEvents"','id="adminApplicationSecurityEventsStatus"','id="adminApplicationSecurityEventsList"','db.rpc("admin_list_application_security_events"','await loadAdminApplicationSecurityEvents()']) {
 if(!html.includes(token))throw new Error("Administrator application activity panel is missing "+token);
}
const applicationSecurityLoaderStart=html.indexOf("async function loadAdminApplicationSecurityEvents()");
const applicationSecurityLoaderEnd=html.indexOf("\nasync function loadAdminServiceAreas",applicationSecurityLoaderStart);
const applicationSecurityLoader=applicationSecurityLoaderStart>=0&&applicationSecurityLoaderEnd>applicationSecurityLoaderStart?html.slice(applicationSecurityLoaderStart,applicationSecurityLoaderEnd):"";
for(const token of ["isCurrentAdminWorkspace()","beginAdminMfaOperation()","isCurrentAdminMfaOperation(operation)","list.replaceChildren()","finally{"]) {
 if(!applicationSecurityLoader.includes(token))throw new Error("Application activity loader must remain admin/MFA scoped and clear stale data: "+token);
}
const documentObjectIntegrityMigration=fs.readFileSync("supabase/migrations/20261218090100_enforce_private_document_object_integrity.sql","utf8").toLowerCase();
for(const token of ["public.admin_review_driver_document","public.admin_review_vehicle_document","public.vehicle_has_current_documents","storage.objects","driver-documents","vehicle-documents","archived_at is null","is_delete_marker","v_document.driver_id::text || '/%'","v_document.driver_id::text || '/' || v_document.vehicle_id::text || '/%'","public.assert_admin_mfa()"]) {
 if(!documentObjectIntegrityMigration.includes(token))throw new Error("Private document object integrity migration is missing a required storage, ownership or MFA guard: "+token);
}
if((documentObjectIntegrityMigration.match(/create or replace function/g)||[]).length!==7)throw new Error("Document integrity migration must define the storage-object helper, both review RPCs, both driver/vehicle readiness checkers, and both driver-eligibility safety triggers.");
const driverReadinessStart=documentObjectIntegrityMigration.indexOf("public.driver_has_current_driver_documents");
const driverReadiness=documentObjectIntegrityMigration.slice(driverReadinessStart);
for(const token of ["driver-documents","private.storage_object_is_current","l.object_path like l.driver_id::text || '/%'","l.document_type = 'identity'","l.document_type = 'drivers_license'","l.valid_until >"]) {
 if(!driverReadiness.includes(token))throw new Error("Driver online eligibility must require current, live private identity and licence objects: "+token);
}
const storageObjectHelper=documentObjectIntegrityMigration.slice(documentObjectIntegrityMigration.indexOf("create or replace function private.storage_object_is_current"),documentObjectIntegrityMigration.indexOf("revoke all on function private.storage_object_is_current"));
for(const token of ["storage.objects","archived_at","is_delete_marker","pg_catalog.pg_attribute","execute v_sql into v_exists using p_bucket_id, p_object_path"]) {
 if(!storageObjectHelper.includes(token))throw new Error("Storage object integrity helper must safely support available Storage schema versions: "+token);
}
const vehicleReadinessStart=documentObjectIntegrityMigration.indexOf("public.vehicle_has_current_documents");
const vehicleReadinessEnd=documentObjectIntegrityMigration.indexOf("public.driver_has_current_driver_documents",vehicleReadinessStart);
const vehicleReadiness=documentObjectIntegrityMigration.slice(vehicleReadinessStart,vehicleReadinessEnd);
for(const token of ["vehicle_registration","insurance","roadworthiness","vehicle-documents","private.storage_object_is_current","l.driver_id::text || '/' || l.vehicle_id::text || '/%'","l.valid_until >"]) {
 if(!vehicleReadiness.includes(token))throw new Error("Vehicle online eligibility must require current approved private registration, insurance and roadworthiness files: "+token);
}
if(!vehicleReadiness.includes("not exists (") || !vehicleReadiness.includes("d.document_type = 'roadworthiness'")) {
 throw new Error("Roadworthiness may only be optional when no roadworthiness record exists; an uploaded pending/rejected record must not be bypassed.");
}
const driverUploadGuardStart=documentObjectIntegrityMigration.indexOf("private.disable_driver_after_core_document_upload()");
const driverUploadGuard=documentObjectIntegrityMigration.slice(driverUploadGuardStart);
for(const token of ["new.document_type not in ('identity','drivers_license')","v_has_active_trip","public.bookings","accepted","arrived","in_progress","public.driver_offers","o.status = 'pending'","b.status = 'pending'","b.driver_id is null","public.notifications","driver_document_offer_withdrawn","is_available = false","return new"]) {
 if(!driverUploadGuard.includes(token))throw new Error("Core driver document replacement must withdraw stale unassigned offers while preserving active trips: "+token);
}
if(!driverUploadGuard.includes("if not v_has_active_trip then") ||
   driverUploadGuard.indexOf("update public.driver_offers")<driverUploadGuard.indexOf("if not v_has_active_trip then")) {
 throw new Error("Pending offers must be withdrawn even during an active trip, without changing that trip or its live presence.");
}
const expiryMonitorStart=documentObjectIntegrityMigration.indexOf("private.disable_ineligible_online_drivers()");
const expiryMonitor=documentObjectIntegrityMigration.slice(expiryMonitorStart);
for(const token of ["returns integer","security definer","set search_path to 'pg_catalog', 'public', 'private'","public.driver_has_current_license(d.id)","public.driver_offers","o.status = 'pending'","b.status = 'pending'","b.driver_id is null","driver_document_offer_withdrawn","public.driver_presence","accepted","arrived","in_progress","return v_disabled"]) {
 if(!expiryMonitor.includes(token))throw new Error("Scheduled core-document expiry/missing-file handling must disable eligible drivers, withdraw unassigned offers, and preserve active trips: "+token);
}
if(!expiryMonitor.includes("and not exists (") || !expiryMonitor.includes("where b.driver_id = d.id")) {
 throw new Error("Scheduled driver offline action must exclude drivers with active trips.");
}
for(const token of ["public.vehicle_has_current_documents(v.id)","public.service_cities","sc.is_active = true","v.verification_status = 'approved'","public.driver_offers","b.status = 'pending'","b.driver_id is null"]) {
 if(!expiryMonitor.includes(token))throw new Error("Driver expiry monitor must retain approved-vehicle and active-Nigeria-service-city rules and withdraw only unassigned offers: "+token);
}
const vehicleExpiryCheckerStart=documentObjectIntegrityMigration.indexOf("create or replace function public.vehicle_has_current_documents");
const vehicleExpiryCheckerEnd=documentObjectIntegrityMigration.indexOf("create or replace function public.driver_has_current_driver_documents",vehicleExpiryCheckerStart);
const vehicleExpiryChecker=documentObjectIntegrityMigration.slice(vehicleExpiryCheckerStart,vehicleExpiryCheckerEnd);
for(const token of ["insurance","vehicle_registration","roadworthiness","vehicle-documents","private.storage_object_is_current","l.valid_until >","not exists ("]) {
 if(!vehicleExpiryChecker.includes(token))throw new Error("Scheduled vehicle expiry/missing-file eligibility must fail closed for current private documents: "+token);
}




const driverObjectGuard=documentObjectIntegrityMigration.slice(documentObjectIntegrityMigration.indexOf("public.admin_review_driver_document"),documentObjectIntegrityMigration.indexOf("public.admin_review_vehicle_document"));
const vehicleObjectGuard=documentObjectIntegrityMigration.slice(documentObjectIntegrityMigration.indexOf("public.admin_review_vehicle_document"),documentObjectIntegrityMigration.indexOf("public.vehicle_has_current_documents"));
for(const [scope,guard,bucket] of [["driver",driverObjectGuard,"driver-documents"],["vehicle",vehicleObjectGuard,"vehicle-documents"]]) {
 if(!guard.includes("if p_status = 'approved' and (") ||
    !guard.includes("private.storage_object_is_current('"+bucket+"'") ||
    !guard.includes("v_document.object_path is null")) {
  throw new Error(scope+" document approval must require a live object in its private bucket through the shared Storage helper.");
 }
 if(!guard.includes("p_status = 'rejected'")) {
  // Rejection must remain possible when an uploaded file is missing or malformed.
  if(guard.indexOf("if p_status = 'approved' and (")<0) throw new Error(scope+" document rejection must not depend on file existence.");
 }
}
const documentReviewFlagStart=html.indexOf("function adminDocumentReviewFlags(");
const documentReviewFlagEnd=html.indexOf("\nfunction adminDocumentExpiryAttention",documentReviewFlagStart);
const documentReviewFlagHelper=documentReviewFlagStart>=0&&documentReviewFlagEnd>documentReviewFlagStart?html.slice(documentReviewFlagStart,documentReviewFlagEnd):"";
for(const token of ["drivers_license","insurance","roadworthiness","valid_until","object_path","expectedDriverId","Multiple pending versions","blocking:true"]) {
 if(!documentReviewFlagHelper.includes(token))throw new Error("Driver/vehicle document review flags are missing a required metadata consistency check: "+token);
}
for(const token of ['"Resolve the blocking metadata flags before approval."','adminDocumentReviewFlags(doc,docs,"driver_id",false)','adminDocumentReviewFlags(doc,docs,"vehicle_id",true,vehicle.driver_id)']) {
 if(!html.includes(token))throw new Error("Document approval controls are not enforcing visible metadata review flags: "+token);
}
const documentAuditMigration=fs.readFileSync("supabase/migrations/20261218090000_add_driver_document_review_audit.sql","utf8").toLowerCase();
for(const token of ["private.driver_document_review_audit","private.capture_driver_document_review_audit()","public.admin_list_driver_document_review_audit","public.assert_admin_mfa()","enable row level security","revoke all on table private.driver_document_review_audit","revoke all on function private.capture_driver_document_review_audit()","revoke all on function public.admin_list_driver_document_review_audit","from public,anon,authenticated","to authenticated","new.review_status","new.reviewed_by","old.review_status","new.document_type","new.driver_id","new.vehicle_id"]) {
 if(!documentAuditMigration.includes(token))throw new Error("Driver document review audit migration is missing a required audit, MFA or permission safeguard: "+token);
}
for(const forbidden of ["object_path","file_url","document_image","ip_address","email"]) {
 if(documentAuditMigration.includes(forbidden))throw new Error("Document audit must not copy private file paths, document content or contact/network fields: "+forbidden);
}
for(const token of ['id="refreshDriverDocumentAudit"','id="driverDocumentAuditStatus"','id="driverDocumentAuditList"','db.rpc("admin_list_driver_document_review_audit"','await loadAdminDriverDocumentAudit()']) {
 if(!html.includes(token))throw new Error("Administrator document decision history is missing "+token);
}
const documentAuditLoaderStart=html.indexOf("async function loadAdminDriverDocumentAudit()");
const documentAuditLoaderEnd=html.indexOf("\nasync function loadAdminVehicleReviews",documentAuditLoaderStart);
const documentAuditLoader=documentAuditLoaderStart>=0&&documentAuditLoaderEnd>documentAuditLoaderStart?html.slice(documentAuditLoaderStart,documentAuditLoaderEnd):"";
for(const token of ["isCurrentAdminWorkspace()","beginAdminMfaOperation(","isCurrentAdminMfaOperation(operation)","list.replaceChildren()","finally{"]) {
 if(!documentAuditLoader.includes(token))throw new Error("Document decision history must remain admin/MFA scoped and clear stale data: "+token);
}
if(!html.includes('"driverDocumentAuditList"')||!html.includes('document.getElementById("driverDocumentAuditStatus")'))throw new Error("Document audit history must be cleared when administrator access is locked.");
const adminMfaChallengeStart=html.indexOf('document.getElementById("adminMfaVerifyChallenge")?.addEventListener("click"');
const adminMfaChallengeEnd=html.indexOf("\n\nasync function loadAdminOperationsOverview()",adminMfaChallengeStart);
const adminMfaChallenge=adminMfaChallengeStart>=0&&adminMfaChallengeEnd>adminMfaChallengeStart?html.slice(adminMfaChallengeStart,adminMfaChallengeEnd):"";
for(const token of ["button.disabled = true","try {","db.auth.mfa.listFactors()","db.auth.mfa.challenge({ factorId: factor.id })","db.auth.mfa.verify({","finally {","isCurrentAdminMfaOperation(operation)"]) {
 if(!adminMfaChallenge.includes(token))throw new Error("Administrator MFA challenge must safely handle asynchronous failures and stale operations: "+token);
}
if(adminMfaChallenge.indexOf("button.disabled = true")>adminMfaChallenge.indexOf("db.auth.mfa.listFactors()") ||
   !adminMfaChallenge.includes('status.textContent = "Administrator tools remain locked."')) {
 throw new Error("Administrator MFA challenge must prevent duplicate submissions and keep tools locked until verification.");
}
const passwordRecoveryStart=html.indexOf("async function updatePassword()");
const passwordRecoveryEnd=html.indexOf("\nfunction timovoPasswordIssue",passwordRecoveryStart);
const passwordRecovery=passwordRecoveryStart>=0&&passwordRecoveryEnd>passwordRecoveryStart?html.slice(passwordRecoveryStart,passwordRecoveryEnd):"";
if(!passwordRecovery.includes('db.auth.updateUser({password})') ||
   !passwordRecovery.includes('db.auth.signOut({scope:"global"})') ||
   passwordRecovery.indexOf('db.auth.signOut({scope:"global"})')<passwordRecovery.indexOf('db.auth.updateUser({password})') ||
   !passwordRecovery.includes("sessionRevokeError")) {
 throw new Error("Password recovery must revoke all sessions after a successful password change and report revocation failures accurately.");
}
if(!html.includes('db.auth.resetPasswordForEmail(email,{redirectTo:"https://timovo.pages.dev"})')) {
 throw new Error("Password recovery must return users to the production TIMOVO site.");
}
const profileSecurityMigration=fs.readFileSync("supabase/migrations/20261218060000_restrict_profile_system_field_updates.sql","utf8");
for(const token of ["revoke update (id, role, created_at, updated_at)","on table public.profiles","from authenticated, anon","comment on column public.profiles.role"]) {
 if(!profileSecurityMigration.toLowerCase().includes(token))throw new Error("Profile system-field migration is missing "+token);
}
const profileUpdateStart=html.indexOf('db.from("profiles").update(');
const profileUpdate=profileUpdateStart<0?"":html.slice(profileUpdateStart,html.indexOf(").eq(",profileUpdateStart));
if(profileUpdateStart<0 || /updated_at|\brole\s*:|\bid\s*:/.test(profileUpdate))throw new Error("Profile editor must not write system-managed profile fields.");
const workspaceMigration=fs.readFileSync("supabase/migrations/20261218050000_add_approved_passenger_workspace_access.sql","utf8");
const dispatchCategoryMigration=fs.readFileSync("supabase/migrations/20261218100000_fix_dispatch_vehicle_category_notifications.sql","utf8").toLowerCase();
for(const token of ["notify_dispatch_ready_drivers_of_new_booking","lower(pg_catalog.btrim(coalesce(new.vehicle_type,'')))","when 'motorcycle' then 'motorcycle'","when 'economy car' then 'car'","when 'comfort car' then 'car'","when 'executive car' then 'car'","when 'van' then 'van'","when 'truck' then 'truck'","v.vehicle_type = v_vehicle_category","driver_presence","interval '90 seconds'","public.driver_has_current_license","public.vehicle_has_current_documents","sc.is_active = true","active_trip.status in ('accepted','arrived','in_progress')"]) {
 if(!dispatchCategoryMigration.includes(token))throw new Error("New-booking dispatch notifications must normalize passenger vehicle labels and retain driver eligibility: "+token);
}

for(const token of ["workspace_role_requests","workspace_role_grants","workspace_role_request_audit","timovo_request_passenger_workspace","timovo_get_my_workspace_access","admin_list_workspace_role_requests","admin_decide_workspace_role_request","admin_list_workspace_role_audit","workspace_role_request_audit_created_idx","revoke update (id,role,created_at,updated_at) on public.profiles from authenticated","assert_admin_mfa","timovo_has_passenger_workspace","revoke all on public.workspace_role_requests from anon,authenticated","Passenger workspaces create their own pending bookings"]) {
 if(!workspaceMigration.includes(token))throw new Error("Additional workspace migration is missing "+token);
}
if(!workspaceMigration.includes("revoke update (id,role,created_at,updated_at) on public.profiles from authenticated") ||
   html.includes("updated_at:new Date().toISOString()") && html.includes('db.from("profiles").update({full_name,phone:normalizedPhone,avatar_url:avatarUrl,updated_at:new Date().toISOString()})')) {
 throw new Error("Profile system-managed fields must not be writable by the client; timestamps are database-managed.");
}
if(!html.includes('id="adminWorkspaceRoleAudit"') || !html.includes('id="workspaceRoleAuditList"') ||
   !html.includes('admin_list_workspace_role_audit') || !html.includes('Locked until administrator MFA is verified.') ||
   !html.includes('latestAdminWorkspaceAuditLoad')) {
 throw new Error("Workspace permission audit must be MFA-protected, read-only and cleared on admin lockout.");
}
if(!html.includes('id="workspaceRoleRequestPanel"') || !html.includes('id="adminWorkspaceRoleRequests"') ||
   !html.includes('timovo_request_passenger_workspace') || !html.includes('admin_decide_workspace_role_request') ||
   !html.includes('admin_list_workspace_role_requests') || !html.includes('renderTimovoWorkspaceSwitcher(role,window.timovoAccountCapabilities)')) {
 throw new Error("Driver workspace request, MFA-protected admin review, and approved workspace switcher must be present.");
}
if(!html.includes('workspaceAccess.passenger_allowed===true') || !html.includes('preferredWorkspace==="passenger"&&capabilities.passengerAllowed')) {
 throw new Error("Workspace switching must use server-granted access, never a browser-selected role alone.");
}
for(const token of ["trip_payment_attempts","trip_refund_requests_select_own_or_admin","timovo_can_view_booking","timovo_can_view_driver_offer","customer_counter_driver_offer","customer_decline_driver_counteroffer","customer_get_pickup_code","v_count<>2","v_count<>3"]) {
 if(!workspaceMigration.includes(token))throw new Error("Passenger workspace access migration is missing the guard for "+token);
}
if(!workspaceMigration.includes("v_count<>7") || !workspaceMigration.includes("public.timovo_has_passenger_workspace()")) {
 throw new Error("Passenger RPCs and booking insertion must enforce the approved additional role.");
}
for(const token of ["customer_accept_driver_offer","customer_cancel_assigned_booking","customer_cancel_pending_booking","customer_decline_driver_offer","customer_get_assigned_driver_details","customer_get_driver_offer_summary","customer_request_trip_refund","regexp_replace(v_definition","(\\mBEGIN\\M)","chr(10)","Could not add an approved passenger-workspace guard"]) {
 if(!workspaceMigration.includes(token))throw new Error("Passenger RPC migration must handle both legacy and strict-fare function definitions: "+token);
}
const strictFareMigration=fs.readFileSync("supabase/migrations/20261217020000_reapply_strict_driver_set_fares_after_workspace_migration.sql","utf8").toLowerCase();
for(const token of ["p_minimum_fare <> p_offered_fare","v_fare := v_offer.offered_fare","negotiation_status is distinct from 'none'","negotiation_enabled is distinct from false","revoke all on function public.customer_counter_driver_offer","no private terms are written"]) {
 if(!strictFareMigration.toLowerCase().includes(token))throw new Error("Driver-set fare-only dispatch policy is incomplete: "+token);
}

const acceptanceStart=strictFareMigration.indexOf("create or replace function public.customer_accept_driver_offer");
const acceptanceEnd=strictFareMigration.indexOf("$function$;",acceptanceStart);
const acceptanceBody=acceptanceStart>=0&&acceptanceEnd>acceptanceStart?strictFareMigration.slice(acceptanceStart,acceptanceEnd):"";
for(const token of [
 "where id = v_booking_id for update",
 "where id = v_driver_id for update",
 "where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id",
 "for update",
 "negotiation_status is distinct from 'none'",
 "negotiation_enabled is distinct from false",
 "update public.driver_offers",
 "where booking_id = v_booking_id and status = 'pending'",
 "where driver_id = v_driver_id and id <> p_offer_id and status = 'pending'",
 "update public.drivers set is_available = false"
]) {
 if(!acceptanceBody.includes(token))throw new Error("Offer acceptance must serialize booking/driver assignment and close competing offers: "+token);
}
if(acceptanceBody.indexOf("where id = v_driver_id for update")>acceptanceBody.indexOf("select 1 from public.bookings active_trip")) {
 throw new Error("Driver lock must be acquired before checking active trips during offer acceptance.");
}




const scheduledDispatchMigration=fs.readFileSync("supabase/migrations/20261218110000_fix_scheduled_dispatch_vehicle_category_notifications.sql","utf8").toLowerCase();
for(const token of [
 "private.notify_drivers_of_scheduled_bookings_entering_dispatch_window",
 "when 'motorcycle' then 'motorcycle'",
 "when 'economy car' then 'car'",
 "when 'comfort car' then 'car'",
 "when 'executive car' then 'car'",
 "when 'van' then 'van'",
 "when 'truck' then 'truck'",
 "b.scheduled_at > pg_catalog.now()",
 "b.scheduled_at <= pg_catalog.now() + interval '30 minutes'",
 "dp.updated_at >= pg_catalog.now() - interval '90 seconds'",
 "public.driver_has_current_license(d.id)",
 "public.vehicle_has_current_documents(v.id)",
 "active_trip.status in ('accepted','arrived','in_progress')",
 "on conflict do nothing"
]) {
 if(!scheduledDispatchMigration.includes(token))throw new Error("Scheduled dispatch notification normalization or eligibility guard is missing: "+token);
}
if(!scheduledDispatchMigration.includes("v.vehicle_type = case")) {
 throw new Error("Scheduled dispatch must match normalized booking categories to canonical vehicle categories.");
}


const bookingExpiryMigration=fs.readFileSync("supabase/migrations/20261218120000_enforce_booking_expiry_in_dispatch_rpcs.sql","utf8").toLowerCase();
for(const token of [
 "driver_submit_fare_offer(uuid,numeric,numeric,uuid)",
 "customer_accept_driver_offer(uuid)",
 "v_booking.created_at <= pg_catalog.now() - interval '30 minutes'",
 "this immediate booking has expired",
 "v_booking.scheduled_at <= pg_catalog.now()",
 "this booking is outside its active dispatch window",
 "the scheduled pickup time has passed",
 "this scheduled booking is not yet in its driver dispatch window"
]) {
 if(!bookingExpiryMigration.toLowerCase().includes(token))throw new Error("Server-side immediate/scheduled booking expiry guard is missing: "+token);
}
const expiryAcceptanceStart=bookingExpiryMigration.indexOf("create or replace function public.customer_accept_driver_offer");
const expiryAcceptanceEnd=bookingExpiryMigration.indexOf("$function$;",expiryAcceptanceStart);
const expiryAcceptanceBody=expiryAcceptanceStart>=0&&expiryAcceptanceEnd>expiryAcceptanceStart?bookingExpiryMigration.slice(expiryAcceptanceStart,expiryAcceptanceEnd):"";
if(!expiryAcceptanceBody.includes("public.admin_users") || expiryAcceptanceBody.includes("public.drivers d where d.id = (select auth.uid())")) {
 throw new Error("Passenger offer acceptance must allow driver accounts with passenger-workspace access while excluding administrators.");
}
if(!expiryAcceptanceBody.includes("public.timovo_has_passenger_workspace()") || !expiryAcceptanceBody.includes("an approved passenger workspace is required.")) {
 throw new Error("SECURITY DEFINER passenger offer acceptance must enforce the approved passenger-workspace grant.");
}
if(!html.includes('and(scheduled_at.is.null,created_at.gte.') || !html.includes('and(scheduled_at.gt.')) {
 throw new Error("Driver dispatch list must hide immediate requests older than 30 minutes.");
}
// Official support contact must be consistent across both legal notices.
// Keep the operating entity/data-controller identity explicitly unresolved until supplied.
const termsNotice=fs.readFileSync("terms.html","utf8");
const privacyNotice=fs.readFileSync("privacy.html","utf8");
for(const [label,notice] of [["Terms of Service",termsNotice],["Privacy Notice",privacyNotice]]) {
 if(!notice.includes('href="mailto:timovo.official@gmail.com"')) throw new Error(label+" must publish the official TIMOVO support email.");
}
if(!termsNotice.includes("does not by itself identify the legal operating entity")) throw new Error("Terms must not imply the support email identifies TIMOVO's legal operator.");
if(!privacyNotice.includes("does not by itself identify the legal data controller")) throw new Error("Privacy Notice must not imply the support email identifies the legal data controller.");

// Official support contact and secure in-app case workflow regression guards.
const supportEmail="timovo.official@gmail.com";
const supportContactCount=(html.match(/mailto:timovo\.official@gmail\.com/g)||[]).length;
if(supportContactCount<4)throw new Error("Official support email must remain available in the footer, safety panel, Support Centre and driver recruitment area.");
if(!html.includes('mailto:'+supportEmail+'?subject=TIMOVO%20Support%20Request'))throw new Error("Customer-facing support links must open a correctly addressed support email.");
if(!html.includes('mailto:'+supportEmail+'?subject=TIMOVO%20Driver%20Enquiry'))throw new Error("Driver recruitment contact must use the official TIMOVO support email.");
for(const token of [
 '["Support cases","Contact TIMOVO and track replies","supportCasesPanel"]',
 '["Support inbox","Respond to passenger and driver cases","supportCasesPanel"]',
 'id="supportCasesPanel"',
 'id="supportCaseCreate"',
 'onclick="submitSupportCase()"',
 'db.rpc("customer_open_support_case"',
 'db.rpc("customer_send_support_message"',
 'db.rpc(admin?"admin_list_support_cases"',
 'db.rpc("admin_reply_support_case"']) {
 if(!html.includes(token))throw new Error("Existing secure in-app support workflow must be preserved: "+token);
}
const supportMigration=fs.readFileSync("supabase/migrations/20261215190000_create_secure_support_case_center.sql","utf8").toLowerCase();
const supportCategoryMigration=fs.readFileSync("supabase/migrations/20261218030000_add_partnership_support_category.sql","utf8").toLowerCase();
const supportRpcMigration=fs.readFileSync("supabase/migrations/20261218130000_fix_partnership_support_case_rpc.sql","utf8").toLowerCase();
if(!supportRpcMigration.includes("p_category is null or p_category not in ('trip','payment','account','driver','partnership','safety','other')"))throw new Error("Support case RPC must reject missing categories and accept the partnership category offered by the UI.");
if(!supportRpcMigration.includes("v_booking.customer_id is distinct from v_user and v_booking.driver_id is distinct from v_user"))throw new Error("Support booking attachment must reject bookings not owned by the signed-in customer or driver, including NULL ownership fields.");

if(!supportCategoryMigration.includes("category in ('trip','payment','account','driver','partnership','safety','other')"))throw new Error("Business and fleet partnership support category must remain enabled.");

for(const token of [
 "alter table public.support_cases enable row level security",
 "alter table public.support_case_messages enable row level security",
 "using(user_id=(select auth.uid()))",
 "public.assert_admin_mfa()",
 "exists(select 1 from public.admin_users a where a.user_id=v_user)",
 "grant execute on function public.customer_open_support_case",
 "grant execute on function public.customer_send_support_message",
 "grant execute on function public.admin_list_support_cases",
 "grant execute on function public.admin_reply_support_case"
]) {
 if(!supportMigration.includes(token))throw new Error("Support case ownership or administrator authorization guard is missing: "+token);
}

const driverArrangementMigration=fs.readFileSync("supabase/migrations/20261218150000_reject_null_driver_vehicle_arrangement.sql","utf8").toLowerCase();
if(!driverArrangementMigration.includes("v_arrangement is null or v_arrangement not in ('own_vehicle','partner_vehicle','rented_leased','no_vehicle')"))throw new Error("Driver vehicle arrangement RPC must reject missing or unsupported arrangement values.");
for(const token of [
 "if v_user_id is null",
 "exists (select 1 from public.admin_users a where a.user_id = v_user_id)",
 "p_partner_vehicle_permission is distinct from true",
 "is_available = false",
 "revoke all on function public.driver_save_vehicle_access_details"
]) {
 if(!driverArrangementMigration.includes(token))throw new Error("Driver vehicle arrangement security safeguard is missing: "+token);
}

// Payment checkout must fail closed when the pending-attempt lookup fails.
// The database partial unique index is the final concurrency guard; this
// static regression check prevents accidental removal of either safeguard.
const paymentCheckout=fs.readFileSync("supabase/functions/trip-payment-checkout/index.ts","utf8");
const openPaymentIndex=fs.readFileSync("supabase/migrations/202612100002_prevent_duplicate_open_payments.sql","utf8").toLowerCase();
if(!paymentCheckout.includes("error: pendingLookupError")) throw new Error("Payment checkout must capture pending-attempt lookup errors.");
if(!paymentCheckout.includes("if (pendingLookupError) return reply(")) throw new Error("Payment checkout must stop safely when the pending-attempt lookup fails.");
if(!paymentCheckout.includes("No new checkout was started.")) throw new Error("Pending payment lookup failure must tell the passenger no new checkout was started.");
if(!openPaymentIndex.includes("create unique index if not exists trip_payment_attempts_one_open_paystack_per_booking")) throw new Error("Database must prevent concurrent open Paystack attempts for the same booking.");
if(!openPaymentIndex.includes("status in ('created', 'pending')")) throw new Error("Open-payment uniqueness must cover both created and pending attempts.");

if(!paymentCheckout.includes("const parsed: unknown = await req.json()")) throw new Error("Payment checkout must parse untrusted JSON as unknown.");
if(!paymentCheckout.includes("typeof body.booking_id === \"string\"")) throw new Error("Payment checkout must reject non-string booking IDs.");
if(!paymentCheckout.includes("typeof body.idempotency_key === \"string\"")) throw new Error("Payment checkout must reject non-string idempotency keys.");
if(!paymentCheckout.includes("const idempotencyKey =")) throw new Error("Payment checkout must use a validated idempotency key.");
if(!paymentCheckout.includes('"Idempotency-Key": idempotencyKey')) throw new Error("Paystack must receive only the validated idempotency key.");
if(!paymentCheckout.includes("error: checkoutUrlSaveError")) throw new Error("Checkout URL persistence errors must be captured.");
if(!paymentCheckout.includes("let checkoutUrlPersisted = Boolean(savedCheckout) && !checkoutUrlSaveError;") || !paymentCheckout.includes("if (!checkoutUrlPersisted)")) throw new Error("Checkout URL persistence must be checked without discarding the initialized Paystack URL.");
if(!paymentCheckout.includes("checkout_url_persisted: checkoutUrlPersisted")) throw new Error("Checkout response must expose the final checkout URL persistence result.");
if(!paymentCheckout.includes("We could not reach Paystack to verify the previous payment. No second checkout was started.")) throw new Error("Verification network failures must preserve the existing pending attempt.");
if(paymentCheckout.includes("age < 30 * 60 * 1000")) throw new Error("Missing-checkout recovery must verify the existing Paystack reference immediately, not wait on an arbitrary age gate.");
if(!paymentCheckout.includes("Retry only the database save, against the same attempt and same URL.")) throw new Error("Checkout URL recovery must retry persistence without reinitializing Paystack.");
if(!paymentCheckout.includes("const retrySave = await admin.from(\"trip_payment_attempts\")")) throw new Error("Checkout URL persistence must have a bounded database-only retry.");
if(!paymentCheckout.includes("checkout_url_persisted: checkoutUrlPersisted")) throw new Error("Checkout response must report the final persistence result after retry.");
if(!paymentCheckout.includes("A network exception does not prove Paystack failed to initialize the reference.")) throw new Error("Initialization network failures must not be treated as definite payment failures.");
const pendingRecoveryStart=paymentCheckout.indexOf("if (existingPending) {");
const providerVerification=paymentCheckout.indexOf("transaction/verify/");
const newPaymentInsert=paymentCheckout.indexOf('admin.from("trip_payment_attempts").insert({');
if(pendingRecoveryStart<0||providerVerification<=pendingRecoveryStart||newPaymentInsert<=providerVerification) throw new Error("An unresolved pending attempt must be verified before a new payment attempt can be inserted.");
if(paymentCheckout.split("transaction/initialize").length-1!==1) throw new Error("Payment recovery must not add another Paystack initialization path.");
const paymentStatus=fs.readFileSync("supabase/functions/trip-payment-status/index.ts","utf8");
if(!paymentStatus.includes("We could not reach Paystack to verify this payment. Its status has not been changed. Do not pay again; refresh and check again shortly.")) throw new Error("Payment return verification must give a safe retry response when Paystack is unreachable.");
if(!paymentStatus.includes("catch {") || !paymentStatus.includes("let verifyResponse: Response;")) throw new Error("Payment return verification must catch provider network failures rather than leave an unhandled exception.");

if (!paymentStatus.includes('.eq("payer_id", userData.user.id)')) throw new Error("Payment return lookup must be restricted to the authenticated payer.");
for (const token of ["tx?.reference !== reference", "tx?.currency !== attempt.currency", "Number(tx?.amount) !== expectedKobo", 'String(tx?.metadata?.booking_id ?? "") !== String(attempt.booking_id)', 'attempt.status !== "pending"', "return reply({ status: \"pending\", reference"]) {
 if (!paymentStatus.includes(token)) throw new Error("Payment return must validate Paystack reference, currency, exact amount, booking metadata and pending state: "+token);
}
if (!paymentStatus.includes("}, 503, origin);") || !paymentStatus.includes("attempt.status !== \"pending\"")) throw new Error("Unreachable Paystack must return a retryable 503 without changing a non-pending attempt.");


const adminRefundSubmission=fs.readFileSync("supabase/functions/admin-submit-trip-refund/index.ts","utf8");
for (const token of [
  'verifiedTransaction?.reference === claim.payment_reference',
  'verifiedTransaction?.currency === "NGN"',
  'String(refundTransactionId) === String(verifiedTransaction.id)',
  'String(refundData?.reference ?? "") === claim.refund_reference',
  'Number(refundData?.amount) === Number(claim.amount_kobo)',
  'status: "needs_attention"',
  'provider_status: "submission_response_unverified"',
]) {
 if (!adminRefundSubmission.includes(token)) throw new Error("Admin refund submission must verify every provider response against the exact payment and request: "+token);
}
const paystackWebhook=fs.readFileSync("supabase/functions/paystack-webhook/index.ts","utf8");
if (!paystackWebhook.includes("const expectedRequestAmountKobo = Math.round(Number(request.amount) * 100);") ||
    !paystackWebhook.includes("eventAmountKobo !== expectedRequestAmountKobo") ||
    !paystackWebhook.includes("Refund amount does not match the selected refund request")) {
 throw new Error("Paystack refund webhooks must match the selected request's exact amount before changing refund status.");
}




// Driver-offer notifications must use one trigger path. Both same-version
// migrations create triggers on the same events; the later ordered migration
// removes the legacy path after extending the authoritative handler.
const offerNotificationMigration=fs.readFileSync("supabase/migrations/20261215171000_notify_driver_when_passenger_declines_revised_fare.sql","utf8").toLowerCase();
for(const token of [
 "drop trigger if exists trg_notify_driver_offer_changes on public.driver_offers",
 "drop trigger if exists trg_notify_new_driver_offer on public.driver_offers",
 "tgname = 'trg_notify_dispatch_offer_events'",
 "expected exactly one authoritative driver-offer notification trigger",
 "new.negotiation_status = 'driver_counter_declined' and old.negotiation_status = 'driver_countered'"
]) {
 if(!offerNotificationMigration.includes(token)) throw new Error("Driver-offer notification migration must retain one authoritative trigger and notify the driver when a passenger declines a revised fare: "+token);
}


// Failed-delivery support queue: keep the panel inside the MFA-protected
// booking monitor, show only operationally necessary fields, and remain read-only.
const failedQueueMarkupStart=html.indexOf('<section id="adminFailedDeliveryQueue"');
const failedQueueMarkupEnd=html.indexOf('</section>',failedQueueMarkupStart);
const failedQueueMarkup=failedQueueMarkupStart>=0&&failedQueueMarkupEnd>failedQueueMarkupStart
  ?html.slice(failedQueueMarkupStart,failedQueueMarkupEnd):"";
for(const token of [
  'id="adminFailedDeliveryQueue"',
  'id="adminFailedDeliveryStatus"',
  'id="adminFailedDeliveryList"',
  'Express &amp; Logistics · unsuccessful deliveries',
  'No retry, reassignment or booking changes are available here.',
]) {
  if(!failedQueueMarkup.includes(token))throw new Error("Read-only failed-delivery queue markup is missing: "+token);
}
const failedQueueInteractiveMarkup=failedQueueMarkup.replace(/<!--[\s\S]*?-->/g," ");
if (/<(?:button|input|select|textarea|form|a)\b/i.test(failedQueueInteractiveMarkup)) {
  throw new Error("Failed-delivery support queue must not expose interactive or navigation controls.");
}
const failedQueueLoadStart=html.indexOf("async function loadAdminBookingMonitor()");
const failedQueueLoadEnd=html.indexOf('document.getElementById("refreshAdminBookings")',failedQueueLoadStart);
const failedQueueLoad=failedQueueLoadStart>=0&&failedQueueLoadEnd>failedQueueLoadStart
  ?html.slice(failedQueueLoadStart,failedQueueLoadEnd):"";
for(const token of [
  "const operation=beginAdminMfaOperation();",
  "if (failedStatus) failedStatus.textContent = \"Checking recent Express and Logistics deliveries…\";",
  "if (failedList) failedList.replaceChildren();",
  '.select("id,service_type,pickup,destination,city,state,journey_type,destination_city,destination_state,status,delivery_status,vehicle_type,driver_id,agreed_fare,scheduled_at,created_at")',
  "if (!isCurrentAdminMfaOperation(operation)||!isCurrentAdminWorkspace()) return;",
  '["express","logistics"].includes(String(item.service_type || "").toLowerCase())',
  'item.delivery_status === "failed_delivery"',
  'String(item.id).slice(0,8)',
  '"Booking created "',
  '.limit(100);',
  '"No unsuccessful Express or Logistics deliveries appear in the latest 100 bookings."',
  "Original failed-delivery record preserved",
  "Failed-delivery cases could not be refreshed."
]) {
  if(!failedQueueLoad.includes(token))throw new Error("Failed-delivery queue refresh/security invariant is missing: "+token);
}
for(const sensitiveField of ["recipient_name","recipient_phone","delivery_instructions","proof_object_path","proof_url","customer_email"]) {
  if(failedQueueLoad.includes(sensitiveField))throw new Error("Read-only failed-delivery queue must not fetch or display sensitive parcel/customer field: "+sensitiveField);
}
if(/\.rpc\s*\(|\.insert\s*\(|\.update\s*\(|\.delete\s*\(|createSignedUrl|storage\.from/.test(failedQueueLoad)) {
  throw new Error("Failed-delivery queue must remain read-only and must not invoke mutations or private proof access.");
}
const failedQueueClearStart=html.indexOf("function clearAdminPrivatePanels()");
const failedQueueClearEnd=html.indexOf("function clearAccountScopedWorkspace",failedQueueClearStart);
const failedQueueClear=failedQueueClearStart>=0&&failedQueueClearEnd>failedQueueClearStart
  ?html.slice(failedQueueClearStart,failedQueueClearEnd):"";
for(const id of ["adminFailedDeliveryStatus","adminFailedDeliveryList"]) {
  if(!failedQueueClear.includes('"'+id+'"'))throw new Error("Failed-delivery queue content must be cleared when administrator access is locked: "+id);
}
if(!failedQueueLoad.includes("if (failedList) failedList.replaceChildren();")||
   !failedQueueLoad.includes("if (failedList) failedList.replaceChildren();\n    return;")) {
  throw new Error("Failed-delivery queue must clear stale results before refresh and after a failed booking query.");
}

// The dashboard showroom is a public, fictional-data design demo. Keep it
// disconnected from live accounts, bookings, payments, location and storage.
const showroom=fs.readFileSync("dashboard-showroom.html","utf8");
for(const token of [
  '<title>TIMOVO | Dashboard Showroom</title>',
  'ROLE-SWITCHING DESIGN PREVIEW',
  'This showroom uses fictional sample information only.',
  'data-role="admin"',
  'data-role="driver"',
  'data-role="passenger"',
  'id="screen" aria-live="polite"',
  'function render(role)',
  'render("admin")',
  'Planned shortcuts · Demo only'
]) {
  if(!showroom.includes(token)) throw new Error("The standalone dashboard showroom is missing a required safe-demo element: "+token);
}
for(const pattern of [
  /createClient\s*\(/i,
  /supabase/i,
  /fetch\s*\(/i,
  /XMLHttpRequest/i,
  /localStorage|sessionStorage/i,
  /WebSocket/i,
  /navigator\.geolocation/i,
  /\b(?:signIn|signUp|createSignedUrl)\s*\(/i,
  /Paystack/i
]) {
  if(pattern.test(showroom)) throw new Error("The public dashboard showroom must not connect to live services or use account, payment, storage or location APIs: "+pattern);
}

// Authentication handoff must clear account-scoped UI, location watchers and
// realtime/polling work whenever the authenticated identity changes or signs out.
const authCallbackStart=html.indexOf("db.auth.onAuthStateChange((event,session)=>");
const authIdentityCommit=html.indexOf("currentUser=nextUser;",authCallbackStart);
const authCallback=authCallbackStart>=0&&authIdentityCommit>authCallbackStart
  ?html.slice(authCallbackStart,authIdentityCommit+ "currentUser=nextUser;".length):"";
for(const token of [
  '"SIGNED_OUT"',
  'if(currentUser?.id!==nextUser?.id)',
  'clearAccountScopedWorkspace();',
  'timovoStopDriverPresenceWatch();',
  'stopDriverTripLocationWatch();',
  'tripChatChannels.clear();',
  'notificationsRealtimeChannel=null',
  'clearInterval(notificationsFallbackTimer)',
  'tripChatPollers.clear();',
  'currentUser=nextUser;'
]) {
  if(!authCallback.includes(token))throw new Error("Auth identity changes and sign-out must clear prior account state and background work: "+token);
}
if(authCallback.indexOf("clearAccountScopedWorkspace();")>authCallback.indexOf("currentUser=nextUser;")) {
  throw new Error("Prior account data must be cleared before the next authenticated identity is committed.");
}
