import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");

function requireText(source, pattern, description) {
  if (!source.includes(pattern)) throw new Error("Missing " + description);
}
function section(start, end, description) {
  const from = html.indexOf(start);
  if (from < 0) throw new Error("Missing " + description + " start");
  const to = html.indexOf(end, from + start.length);
  if (to < 0) throw new Error("Missing " + description + " end");
  return html.slice(from, to);
}

// Passenger booking cards use one complete route preview instead of separate pickup/destination map links.
const passengerBookingRenderer=section(
  "async function loadBookingsInternal(loadId){",
  "function statusMessage(",
  "passenger booking renderer"
);
for(const value of [
  "const pickupMapAddress=",
  "const destinationMapAddress=",
  "routeMap.href=",
  'routeMap.textContent="Preview full journey in Maps";',
  "routeMap.setAttribute(\"aria-label\",\"Preview this booking from pickup to destination in Google Maps\")"
]){
  requireText(passengerBookingRenderer,value,"single passenger full-route map action: "+value);
}
if(passengerBookingRenderer.includes("pickupMap=document.createElement")||passengerBookingRenderer.includes("destinationMap=document.createElement")){
  throw new Error("Duplicate pickup and destination map buttons remain on passenger booking cards.");
}

// Route previews must encode user-entered addresses, use validated coordinates
// only, and open an external map without granting it access to the app window.
for (const value of [
  'latitude!==null&&latitude!==undefined&&String(latitude).trim()!==""',
  'longitude!==null&&longitude!==undefined&&String(longitude).trim()!==""',
  'Number.isFinite(Number(latitude))&&Number.isFinite(Number(longitude))',
  'Number(latitude)>=-90&&Number(latitude)<=90',
  'Number(longitude)>=-180&&Number(longitude)<=180',
  '[item.pickup,item.city,item.state,"Nigeria"].filter(Boolean).join(", ")',
  '[item.destination,item.journey_type==="intercity"?item.destination_city:item.city,item.journey_type==="intercity"?item.destination_state:item.state,"Nigeria"].filter(Boolean).join(", ")',
  '"https://www.google.com/maps/dir/?api=1&origin="+encodeURIComponent(pickupMapAddress)+"&destination="+encodeURIComponent(destinationMapAddress)+"&travelmode=driving"',
  'routeMap.target="_blank";routeMap.rel="noopener noreferrer";',
  'if(pickupMapAddress&&destinationMapAddress){',
  'routeMap.textContent="Preview full journey in Maps";',
  'routeMap.setAttribute("aria-label","Preview this booking from pickup to destination in Google Maps");',
  'encodeURIComponent(pickupMapAddress)',
  'encodeURIComponent(destinationMapAddress)'
]) requireText(passengerBookingRenderer,value,"safe full-route map preview invariant: "+value);

// Execute the actual coordinate validator against malformed and boundary inputs,
// rather than relying only on source-text assertions.
const coordinateValidatorMatch=html.match(/const validBookingMapPoint=\(latitude,longitude\)=>[^;]+;/);
if(!coordinateValidatorMatch) throw new Error("Passenger route coordinate validator could not be extracted.");
const validBookingMapPoint=vm.runInNewContext(coordinateValidatorMatch[0]+";validBookingMapPoint");
for(const [latitude,longitude] of [
  [0,0],["-90","180"],["90","-180"]
]){
  if(!validBookingMapPoint(latitude,longitude)) throw new Error("Valid geographic boundary coordinates must be accepted: "+latitude+","+longitude);
}
for(const [latitude,longitude] of [
  [null,1],[1,null],["",1],[1,"   "],["NaN",1],[1,"Infinity"],
  [91,0],[-91,0],[0,181],[0,-181],[undefined,undefined]
]){
  if(validBookingMapPoint(latitude,longitude)) throw new Error("Invalid route coordinates must be rejected: "+latitude+","+longitude);
}

// Live driver markers must reject null, blank, non-finite and out-of-range
// coordinates rather than coercing null to (0, 0) in the Gulf of Guinea.
const liveCoordinateValidatorMatch=html.match(/const validLiveDriverPoint=\(latitude,longitude\)=>[^;]+;/);
if(!liveCoordinateValidatorMatch) throw new Error("Live driver coordinate validator could not be extracted.");
const validLiveDriverPoint=vm.runInNewContext(liveCoordinateValidatorMatch[0]+";validLiveDriverPoint");
for(const [latitude,longitude] of [[0,0],["-90","180"],["90","-180"]]){
  if(!validLiveDriverPoint(latitude,longitude)) throw new Error("Valid live driver coordinates must be accepted: "+latitude+","+longitude);
}
for(const [latitude,longitude] of [[null,1],[1,null],["",1],[1,"   "],["NaN",1],[1,"Infinity"],[91,0],[-91,0],[0,181],[0,-181],[undefined,undefined]]){
  if(validLiveDriverPoint(latitude,longitude)) throw new Error("Invalid live driver coordinates must be rejected: "+latitude+","+longitude);
}
requireText(html,'filter(d=>validLiveDriverPoint(d.approximate_latitude,d.approximate_longitude))',"live driver list rejects invalid GPS coordinates");

// Live driver distance labels must never show NaN or a fabricated zero distance.
const liveDistanceFormatterMatch=html.match(/const liveDriverDistanceLabel=distance=>\{[\s\S]*?\};/);
if(!liveDistanceFormatterMatch) throw new Error("Live driver distance formatter could not be extracted.");
const liveDriverDistanceLabel=vm.runInNewContext("("+liveDistanceFormatterMatch[0].replace(/^const liveDriverDistanceLabel=/,"").replace(/;$/,"")+")");
for(const [input,expected] of [[0,"0 m"],[950,"950 m"],[1250,"1.3 km"],[null,"Distance unavailable"],[undefined,"Distance unavailable"],["","Distance unavailable"],["NaN","Distance unavailable"],[-1,"Distance unavailable"]]){
  if(!liveDriverDistanceLabel(input).startsWith(expected)) throw new Error("Unexpected live driver distance label for "+String(input));
}
requireText(html,"const distanceLabel=liveDriverDistanceLabel(driver.distance_m);","live driver cards validate distance before display");

// Passenger offer eligibility must be reconciled periodically even while
// Realtime is connected, because driver availability/location can change
// without mutating the driver's existing offer row.
const dispatchRealtime = section(
  "let notificationsRealtimeChannel=null;",
  "async function syncNotificationsRealtime(){",
  "dispatch realtime and offer polling"
);
for (const value of [
  "let passengerOfferPollTimer=null;",
  "if(passengerOfferPollTimer){clearInterval(passengerOfferPollTimer);passengerOfferPollTimer=null;}",
  'if(role==="passenger"){',
  "passengerOfferPollTimer=setInterval(()=>{",
  'window.timovoAccountRole!=="passenger"',
  'history?.querySelector(\'[data-trip-status="pending"]\')',
  "void loadBookings();",
  "},30000);"
]) requireText(dispatchRealtime,value,"passenger offer availability refresh invariant: "+value);

// Workspace switching is serialized so overlapping taps cannot load an older
// role after a newer passenger/driver selection.
const workspaceSwitch = section(
  "let latestWorkspaceSwitch=0;",
  "function renderTimovoRoleQuickAccess(role){",
  "workspace switch serialization"
);
for (const value of [
  "const switchId=++latestWorkspaceSwitch",
  "const isCurrentSwitch=()=>switchId===latestWorkspaceSwitch",
  "if(!isCurrentSwitch())return;",
  "await refreshAccount(user)",
  "if(isCurrentSwitch()&&window.timovoAccountRole===workspace)"
]) requireText(workspaceSwitch, value, "workspace switch concurrency invariant: " + value);

// Profile restore must use the signed-in user's own row and restore the
// persisted avatar after a fresh page load.
const profileLoad = section(
  "async function loadProfile(){",
  "async function loadCommunicationPreferences(){",
  "profile restore"
);
for (const value of [
  'select("full_name,phone,avatar_url")',
  '.eq("id",expectedUserId)',
  "(!expectedRole||window.timovoAccountRole===expectedRole)",
  'profile.avatar_url||authProfile.avatar_url',
  "applyAvatar(avatarPreview)",
  "applyAvatar(dashboardAvatar)"
]) requireText(profileLoad, value, "profile restore invariant: " + value);
// A failed profile-row read must still use the signed-in user's Auth metadata,
// and a broken/stale public image URL must fall back instead of leaving a blank avatar.
for (const value of [
  'if(error)message("profileMessage","Your saved account details are being restored from your secure sign-in profile.")',
  'const avatarUrl=currentProfileAvatarUrl||fallbackAvatar;',
  'image.onerror=()=>{image.onerror=null;image.src=fallbackAvatar;};',
  'image.src=avatarUrl;'
]) requireText(profileLoad, value, "profile avatar recovery invariant: " + value);
const avatarFallbackIndex=profileLoad.indexOf("const avatarUrl=currentProfileAvatarUrl||fallbackAvatar;");
const avatarApplyIndex=profileLoad.indexOf("applyAvatar(avatarPreview);");
if(avatarFallbackIndex<0||avatarApplyIndex<avatarFallbackIndex) throw new Error("Profile avatars must be resolved from saved data or fallback before rendering.");

const profileLoadOrder = [
  "const loadId=++latestProfileLoad;",
  "const expectedUserId=currentUser?.id||null;",
  "const expectedRole=window.timovoAccountRole||null;",
  "const isProfileCurrent=()=>",
  'db.from("profiles").select("full_name,phone,avatar_url").eq("id",expectedUserId).maybeSingle()',
  "if(!isProfileCurrent())return;",
  "currentProfileAvatarUrl=profile.avatar_url||authProfile.avatar_url||authProfile.picture||\"\";",
  "if(!isProfileCurrent())return;",
  "applyAvatar(avatarPreview);",
  "applyAvatar(dashboardAvatar);"
];
let previousRestoreStep=-1;
for(const step of profileLoadOrder){
  const nextRestoreStep=profileLoad.indexOf(step,previousRestoreStep+1);
  if(nextRestoreStep<0) throw new Error("Profile restore must remain tied to the latest signed-in user and workspace: "+step);
  previousRestoreStep=nextRestoreStep;
}
if(!profileLoad.includes("const profileUser=currentUser;")||
   !profileLoad.includes("profileUser.id!==expectedUserId")||
   !profileLoad.includes("if(!expectedUserId){if(panel)panel.classList.add(\"hidden\");return;}")){
  throw new Error("Profile restore must stop for signed-out or mismatched account identities.");
}



// iPhone photo preparation must explicitly support HEIC/HEIF and sequence MIME
// variants, convert them to bounded JPEGs, and always release temporary resources.
const photoPreparation = section(
  "async function timovoPrepareProfilePhoto(file){",
  'document.getElementById("profilePhoto").addEventListener("change",async event=>',
  "profile photo preparation"
);
for (const value of [
  '"image/heic","image/heif","image/heic-sequence","image/heif-sequence"',
  'typeof createImageBitmap==="function"',
  "await createImageBitmap(file)",
  "await image.decode()",
  "const maxUploadBytes=5*1024*1024",
  "for(const maxSide of [1200,1000,800])",
  "for(const quality of [0.86,0.76,0.66,0.56])",
  'contextCanvas.toBlob(resolve,"image/jpeg",quality)',
  "jpeg.size<=maxUploadBytes",
  'new File([jpeg],"timovo-profile-photo.jpg",{type:"image/jpeg"',
  "The converted photo is larger than the upload limit.",
  "source.close()",
  "URL.revokeObjectURL(objectUrl)"
]) requireText(photoPreparation, value, "iPhone photo preparation invariant: " + value);

// A photo upload is not considered saved until the profile row confirms the
// same authenticated user and exact public URL.
const photoUpload = section(
  'document.getElementById("profilePhoto").addEventListener("change",async event=>',
  'document.getElementById("saveProfile").addEventListener("click",async()=>',
  "profile photo upload"
);
for (const value of [
  "db.auth.getUser()",
  "const uploadRole=window.timovoAccountRole||null",
  "window.timovoAccountRole===uploadRole",
  'db.storage.from("profile-photos").upload(path,uploadFile',
  "uploadedFile?.path!==path",
  "TIMOVO could not confirm the uploaded photo.",
  '.update({avatar_url:data.publicUrl})',
  '.eq("id",uploadUserId).select("id,avatar_url").maybeSingle()',
  '.select("id,avatar_url").eq("id",uploadUserId).maybeSingle()',
  "verifiedAvatar.id!==uploadUserId",
  "verifiedAvatar.avatar_url!==data.publicUrl",
  "The photo uploaded, but TIMOVO could not re-verify the saved profile.",
  "savedAvatar.id!==uploadUserId",
  "savedAvatar.avatar_url!==data.publicUrl",
  'db.auth.updateUser({data:{avatar_url:currentProfileAvatarUrl}})',
  "profilePhotoUploadInProgress=true",
  "file.size>15*1024*1024",
  "Choose a JPG, PNG, WEBP or iPhone HEIC photo under 15MB.",
  "TIMOVO will compress it to fit the 5MB upload limit."
]) requireText(photoUpload, value, "photo upload invariant: " + value);
const photoCompressionPreparation = section(
  "async function timovoPrepareProfilePhoto(file){",
  'document.getElementById("profilePhoto").addEventListener("change",async event=>',
  "profile photo preparation"
);
for (const value of [
  "const isHeic=heicTypes.includes(String(file.type||\"\").toLowerCase())",
  "const maxUploadBytes=5*1024*1024",
  "if(!isHeic&&file.size<=maxUploadBytes)return file",
  "if(jpeg.size<=maxUploadBytes)",
  "new File([jpeg],\"timovo-profile-photo.jpg\",{type:\"image/jpeg\""
]) requireText(photoCompressionPreparation, value, "photo compression invariant: " + value);
if (photoUpload.includes("updated_at")) throw new Error("Profile photo upload must not submit the database-managed timestamp.");

const photoUploadOrder = [
  '.upload(path,uploadFile',
  '.update({avatar_url:data.publicUrl})',
  'if(avatarSaveError||!savedAvatar||savedAvatar.id!==uploadUserId||savedAvatar.avatar_url!==data.publicUrl)',
  '.select("id,avatar_url").eq("id",uploadUserId).maybeSingle()',
  'if(avatarReadError||!verifiedAvatar||verifiedAvatar.id!==uploadUserId||verifiedAvatar.avatar_url!==data.publicUrl)',
  'currentProfileAvatarUrl=verifiedAvatar.avatar_url;',
  'db.auth.updateUser({data:{avatar_url:currentProfileAvatarUrl}})',
  'preview.src=currentProfileAvatarUrl',
  'Your profile photo is saved.'
];
let previousPhotoStep = -1;
for (const step of photoUploadOrder) {
  const nextPhotoStep = photoUpload.indexOf(step, previousPhotoStep + 1);
  if (nextPhotoStep < 0) throw new Error("Profile photo save/read-back sequence is missing or out of order: " + step);
  previousPhotoStep = nextPhotoStep;
}


// Name/phone saves must target the same signed-in user, verify the returned
// row, and preserve the avatar URL rather than relying on local preview state.
const profileSave = section(
  'document.getElementById("saveProfile").addEventListener("click",async()=>',
  "async function sendPasswordReset(){",
  "profile save"
);
for (const value of [
  "db.auth.getUser()",
  "expectedProfileRole=window.timovoAccountRole||null",
  "window.timovoAccountRole===expectedProfileRole",
  "authResult.data?.user?.id!==profileUserId",
  '.update({full_name,phone:normalizedPhone,avatar_url:avatarUrl})',
  '.eq("id",profileUserId).select("id,full_name,phone,avatar_url").maybeSingle()',
  "savedProfile.id!==profileUserId",
  '(savedProfile.avatar_url||"")!==avatarUrl',
  'db.auth.updateUser({data:{full_name:savedProfile.full_name||full_name,phone:savedProfile.phone||normalizedPhone,avatar_url:currentProfileAvatarUrl}})'
]) requireText(profileSave, value, "profile save invariant: " + value);
if (profileSave.includes("updated_at") || profileSave.includes("role:")) {
  throw new Error("Profile editor must not submit system-managed timestamp or role fields.");
}

 // Profile saves must validate and normalize user input before any write,
 // confirm the signed-in identity before the database update, and never show
 // success when the database response is missing, mismatched or unsuccessful.
 for (const value of [
  "const full_name=nameField.value.trim();",
  "const phone=phoneField.value.trim();",
  "full_name.length<2||full_name.length>100",
  'const compactPhone=phone.replace(/[\\s().-]/g,"");',
  "/^0[789]\\d{9}$/.test(compactPhone)",
  'normalizedPhone="+234"+compactPhone.slice(1)',
  '/^\\+?[1-9]\\d{7,14}$/.test(compactPhone)',
  'status.textContent="Your sign-in could not be confirmed. Sign in again before updating your profile."',
  'Your profile could not be saved. Check your connection and try again.',
  'status.textContent="TIMOVO could not confirm the saved profile. Refresh your profile before trying again."',
  'status.textContent="Your profile details were received, but the photo could not be confirmed as saved. Please try again."',
  'status.textContent="The save response could not be confirmed. Refresh your profile to verify the saved details before retrying."',
 ]) requireText(profileSave,value,"profile save validation/recovery invariant: "+value);
 const profileWriteIndex=profileSave.indexOf('.update({full_name,phone:normalizedPhone,avatar_url:avatarUrl})');
 const profileAuthIndex=profileSave.indexOf('authResult.data?.user?.id!==profileUserId');
 const profileSuccessIndex=profileSave.indexOf('message("authMessage","Your profile picture and details have been updated.")');
 const profileErrorIndex=profileSave.indexOf('if(error){status.textContent=');
 if(profileAuthIndex<0||profileWriteIndex<0||profileAuthIndex>profileWriteIndex)
  throw new Error("Profile update must verify the authenticated user before writing the profile row.");
 if(profileErrorIndex<0||profileSuccessIndex<0||profileErrorIndex>profileSuccessIndex)
  throw new Error("Profile success must only be reachable after database error and returned-row checks.");
 if(profileSave.indexOf("button.disabled=true")>profileAuthIndex)
  throw new Error("Profile save must lock the submit button before asynchronous account verification.");
 if(profileSave.indexOf("finally{")<profileWriteIndex||profileSave.indexOf("if(isProfileContextCurrent())button.disabled=false;")<0)
  throw new Error("Profile save must restore the button for the same active account after completion.");
 if(profileSave.includes("localStorage.setItem")||profileSave.includes("sessionStorage.setItem"))
  throw new Error("Profile persistence must use the authenticated database record, not browser-only storage.");

// Passenger booking must guard duplicate submissions, validate the route and
// phone number, enforce schedule bounds, and let the database own final rules.
const bookingStart = html.indexOf('document.getElementById("bookingForm").addEventListener("submit",async event=>');
if (bookingStart < 0) throw new Error("Missing passenger booking handler");
const booking = html.slice(bookingStart, bookingStart + 14000);
for (const value of [
  "event.preventDefault()",
  "if(bookingSubmissionInProgress)return",
  "pickupValue.length<3||pickupValue.length>180",
  "destinationValue.length<3||destinationValue.length>180",
  "normalizedPickup===normalizedDestination",
  "!/^(?:\\+?234|0)[789]\\d{9}$/.test(normalizedPhone)",
  "scheduledAt",
  "bookingSubmissionInProgress=true",
  'db.from("bookings").insert(booking).select("id,status").single()',
  'createdBooking.status!=="pending"',
  'const bookingReference=String(createdBooking.id).slice(0,8).toUpperCase();',
  'Status: Pending.',
  "No driver has been dispatched or assigned yet.",
  "if(isBookingSessionCurrent()&&submitButton?.isConnected)",
  "submitButton.disabled=false",
  "submitButton.textContent=originalButtonText"
]) requireText(booking, value, "booking invariant: " + value);

// Express and Logistics must collect and validate recipient/parcel details in
// the passenger form before submitting the booking; ordinary rides must not
// inherit courier-only data.
const courierBookingTokens = [
  'const deliveryFields=selectedService==="express"||selectedService==="logistics";',
  'const recipientName=(document.getElementById("recipientName")?.value||"").trim().replace(/\\s+/g," ");',
  'const recipientPhoneRaw=(document.getElementById("recipientPhone")?.value||"").trim();',
  'const normalizedRecipientPhone=recipientPhoneRaw.replace(/[\\s().-]/g,"");',
  'const packageDescription=(document.getElementById("packageDescription")?.value||"").trim();',
  'const packageCategory=document.getElementById("packageCategory")?.value||null;',
  'const packageWeight=packageWeightRaw===""?null:Number(packageWeightRaw);',
  'recipientName.length<2||recipientName.length>120',
  '!/^(?:\\+?234|0)[789]\\d{9}$/.test(normalizedRecipientPhone)',
  '!["document","parcel","food","fragile","commercial_goods","other"].includes(packageCategory)',
  'packageDescription.length<3||packageDescription.length>500',
  '!Number.isFinite(packageWeight)||packageWeight<0.1||packageWeight>1000',
  'deliveryInstructions.length>1000',
  'recipient_name:deliveryFields?recipientName:null',
  'recipient_phone:deliveryFields?normalizedRecipientPhone:null',
  'package_description:deliveryFields?packageDescription:null',
  'package_category:deliveryFields?packageCategory:null',
  'package_weight_kg:deliveryFields?packageWeight:null',
  'delivery_instructions:deliveryFields?(deliveryInstructions||null):null'
];
for (const value of courierBookingTokens) {
  requireText(booking, value, "Express/Logistics booking invariant: " + value);
}
const courierValidationStart = booking.indexOf('if(deliveryFields){');
const courierValidationEnd = booking.indexOf('const journeyType=', courierValidationStart);
const courierInsertIndex = booking.indexOf('db.from("bookings").insert(booking)');
if (courierValidationStart < 0 || courierValidationEnd < courierValidationStart ||
    courierInsertIndex < courierValidationEnd) {
  throw new Error("Express/Logistics recipient and parcel validation must complete before the booking insert.");
}

const driverOfferHandler = section(
  "async function loadDriverOpenBookingsInternal() {",
  "function statusMessage(text) {",
  "driver fare-offer context isolation"
);
requireText(driverOfferHandler, "if(!window.confirm(fareReview))return;\n        if(!isCurrent())return;", "fare offer context must be current after confirmation");
requireText(driverOfferHandler, "const locationReadyForOffer=!presenceError&&hasFreshDriverLocation&&presenceAge>=0&&presenceAge<=90000;", "fare offers require a fresh, successfully verified driver location");
requireText(driverOfferHandler, 'send.textContent="Share live location first";', "stale-location fare offers must be visibly blocked");
requireText(driverOfferHandler, "Date.now()-new Date(driverPresence.updated_at).getTime()>90000", "fare offer location freshness must be rechecked at submission time");
requireText(driverOfferHandler, "Share live location and refresh your requests before sending a fare offer.", "stale-location recovery guidance");
requireText(driverOfferHandler, "catch (error) {\n          if(isCurrent())statusMessage(", "stale fare-offer errors must not update another workspace");
requireText(driverOfferHandler, "if(isCurrent()&&send.isConnected)", "driver fare controls must only recover in the original connected workspace");
requireText(driverOfferHandler, 'send.textContent = "Send fare to passenger"', "driver fare send control must restore its label after a current request");

// Driver request cards should append their fare explanation once without
// moving the already-rendered title and route to the bottom of the card.
const driverOpenBookings = section(
  "async function loadDriverOpenBookings()",
  "function statusMessage(text)",
  "driver open-booking card layout"
);
requireText(driverOpenBookings, "card.append(journeyBadge,title,route,requestDetails,requestAge);", "driver request card initial reading order");
requireText(driverOpenBookings, "card.appendChild(fareNote);", "fare explanation appended after route details");
if (driverOpenBookings.includes("card.append(title, route, fareNote);")) throw new Error("Driver request card must not move its title and route after request details.");

// Active-trip refresh controls must not be re-enabled by an obsolete
// request after the account or workspace changes.
const activeTripRefresh = section(
  "async function loadDriverActiveTripsInternal",
  "function bookingVehicleCategory",
  "driver active-trip refresh control"
);
requireText(activeTripRefresh, "finally{if(isCurrent()&&refreshTrips.isConnected){refreshTrips.disabled=false;", "active-trip refresh cleanup must verify current account and role");

// Driver navigation must reject out-of-range pickup coordinates and fall back
// to the written address, matching destination-coordinate validation.
const activeTripNavigation = section(
  "async function loadDriverActiveTripsInternal",
  "function bookingVehicleCategory",
  "driver active-trip navigation coordinates"
);
for (const value of [
  "Number(trip.pickup_latitude)>=-90",
  "Number(trip.pickup_latitude)<=90",
  "Number(trip.pickup_longitude)>=-180",
  "Number(trip.pickup_longitude)<=180",
  "Number(trip.destination_latitude)>=-90",
  "Number(trip.destination_longitude)<=180"
]) requireText(activeTripNavigation, value, "active-trip navigation coordinate invariant: " + value);

// Driver request-list network failures must recover without writing into a
// different account, role, or newer overlapping refresh.
const driverOpenBookingsWrapper = section(
  "async function loadDriverOpenBookings(){",
  "async function loadDriverOpenBookingsInternal()",
  "driver open-booking network recovery"
);
for (const value of [
  "const expectedUserId=currentUser?.id||null",
  "const expectedLoadId=latestDriverOpenBookingsLoad+1",
  "await loadDriverOpenBookingsInternal()",
  "catch(_)",
  "latestDriverOpenBookingsLoad!==expectedLoadId",
  'expectedRole!=="driver"',
  "Booking requests could not be confirmed"
]) requireText(driverOpenBookingsWrapper, value, "driver request-list recovery invariant: " + value);

// Completed-trip history must reject older overlapping loads and account switches.
const completedTripsLoader = section(
  "let latestDriverCompletedTripsLoad=0;",
  "async function loadAdminDashboard",
  "driver completed-trip history isolation"
);
for (const value of [
  "const loadId=++latestDriverCompletedTripsLoad",
  "loadId===latestDriverCompletedTripsLoad",
  'window.timovoAccountRole===role',
  "latestDriverCompletedTripsLoad++"
]) requireText(completedTripsLoader, value, "completed-trip history invariant: " + value);

// Driver weekly goals must ignore older overlapping requests and any response
// from a workspace that is no longer the active driver workspace.
const weeklyGoalsLoader = section(
  "let latestDriverWeeklyGoalsLoad=0;",
  "async function loadDriverVehicles()",
  "driver weekly goals loader"
);
for (const value of [
  "const loadId=++latestDriverWeeklyGoalsLoad",
  'role!=="driver"',
  "loadId===latestDriverWeeklyGoalsLoad",
  'window.timovoAccountRole==="driver"',
  "await db.rpc(\"driver_get_my_weekly_goal\")"
]) requireText(weeklyGoalsLoader, value, "driver weekly goals invariant: " + value);

// Live trip-location writes must be bound to the originating driver and
// invalidated when the account/workspace changes.
const tripLocationWriter = section(
  "let latestDriverTripLocationWrite=0;",
  "function stopDriverTripLocationWatch(){",
  "driver trip-location writer"
);
for (const value of [
  'window.timovoAccountRole!=="driver"',
  "const writeId=++latestDriverTripLocationWrite",
  "const bookingIds=[...sharedLocationBookingIds]",
  "const stoppedBookingIds=bookingIds.filter(id=>!sharedLocationBookingIds.has(id))",
  'db.from("driver_locations").delete().eq("booking_id",id).eq("driver_id",driverId)',
  "if(!isCurrent())return;",
  "currentUser?.id===driverId",
  "writeId===latestDriverTripLocationWrite",
  "if(!isCurrent())return;",
  "if(writeId===latestDriverTripLocationWrite)driverLocationWriteBusy=false"
]) requireText(tripLocationWriter, value, "trip location writer invariant: " + value);

// Stopping live trip location sharing must recover from both returned
// database errors and rejected requests without losing the active share state.
const stopTripLocation = section(
  "async function stopTripLocationSharing(bookingId) {",
  "let latestDriverActiveTripsLoad=0;",
  "stop trip location recovery"
);
for (const value of [
  "let stopError=null",
  "try {",
  "stopError=result.error||null",
  "catch (_) { stopError=true; }",
  "if(!isCurrent())return;",
  "sharedLocationBookingIds.add(bookingId)"
]) requireText(stopTripLocation, value, "stop trip location invariant: " + value);

// Account/workspace teardown must invalidate support and weekly-goal reads,
 // and remove their previous rendered data before another role is shown.
const workspaceCleanup = section(
  "function clearAccountScopedWorkspace()",
  "async function loadAdminPassengerSupport(){",
  "account workspace cleanup"
);
for (const value of [
  "latestSupportCasesLoad++",
  "latestDriverWeeklyGoalsLoad++",
  '"driverWeeklyGoals","supportCaseList","adminSupportCaseList"'
]) requireText(workspaceCleanup, value, "account cleanup invariant: " + value);
for (const id of ["profileFullName","profilePhone","profileLoginEmail","dashboardProfileEmail","profileAvatarPreview","dashboardProfileAvatar"]) {
  if (!workspaceCleanup.includes('"'+id+'"')) throw new Error("Account transitions must clear prior profile identity display: "+id);
}
// Verify the cleanup actually removes stale values and image URLs, rather than
// merely mentioning the element IDs in an unrelated selector.
for (const value of [
  'if(field){if("value" in field)field.value="";else field.textContent="";}',
  'if(image)image.removeAttribute("src");',
  'if (profileName) profileName.textContent = "";',
  'if (profilePhone) profilePhone.textContent = "";',
  'currentProfileAvatarUrl = "";',
  'latestProfileLoad++;',
  'latestProfilePhotoUpload++;'
]) requireText(workspaceCleanup,value,"account identity teardown behavior: "+value);
if (workspaceCleanup.indexOf('latestProfileLoad++;') > workspaceCleanup.indexOf('currentProfileAvatarUrl = "";')) {
  throw new Error("Profile loads must be invalidated before account avatar state is cleared.");
}

// Support queue reads and both customer/admin reply actions must stay tied
// to the same authenticated workspace; admin replies require current MFA access.
const supportStart = html.indexOf("let latestSupportCasesLoad=0;");
const supportFunctionStart = html.indexOf("async function loadSupportCases(){", supportStart);
const supportEnd = html.indexOf("\nasync function ", supportFunctionStart + 30);
if (supportStart < 0 || supportFunctionStart < 0 || supportEnd < 0) throw new Error("Missing support cases loader section");
const supportLoader = html.slice(supportStart, supportEnd);
for (const value of [
  "const loadId=++latestSupportCasesLoad",
  "loadId===latestSupportCasesLoad",
  "host.isConnected",
  "isCurrentAdminWorkspace()",
  "if(!reply.value.trim()||!isCurrent()||!isCurrentAdminWorkspace())return",
  "admin_reply_support_case",
  "if(!reply.value.trim()||!isCurrent())return",
  "customer_send_support_message",
  "The reply could not be confirmed",
  "Your reply could not be confirmed"
]) requireText(supportLoader, value, "support case isolation invariant: " + value);

// Passenger cancellation must verify the server's exact booking reference and
// terminal status, not treat a successful HTTP/RPC response as proof alone.
const passengerCancellationStart=html.indexOf("if(item.driver_id && [\"accepted\",\"arrived\"].includes(item.status)){");
const passengerCancellationEnd=html.indexOf("history.appendChild(div);",passengerCancellationStart);
const passengerCancellation=html.slice(passengerCancellationStart,passengerCancellationEnd);
for(const value of [
  'db.rpc("customer_cancel_assigned_booking"',
  'data:cancelData,error:cancelError',
  'cancelData.status!=="cancelled"',
  'cancelData.booking_id!==item.id',
  'db.rpc("customer_cancel_pending_booking"',
  'cancel.disabled=false',
  'cancelAssigned.disabled=false',
  'if(!isCurrentPassengerLoad())return;',
  'Refresh My bookings and verify'
]) requireText(passengerCancellation,value,"passenger cancellation confirmation invariant: "+value);
if(passengerCancellationStart<0||passengerCancellationEnd<0)throw new Error("Passenger cancellation action section is missing.");

// Driver trip cancellation and status transitions must recover from network
// failures without updating a different account or re-enabling stale controls.
const driverTripActions = section(
  "async function loadDriverActiveTripsInternal",
  "function bookingVehicleCategory",
  "driver trip action recovery"
);
for (const value of [
  'cancelTrip.onclick=async()=>{',
  'if(!isCurrent()||cancelTrip.disabled)return;',
  'db.rpc("driver_cancel_assigned_booking"',
  "catch(error){",
  "statusMessage(\"We couldn't confirm cancellation. Refresh active trips before trying again.\")",
  "finally{",
  "if(isCurrent()&&cancelTrip.isConnected)cancelTrip.disabled=false",
  'button.onclick = async () => {',
  'db.rpc("driver_update_trip_status"',
  "if(!isCurrent())return;",
  "statusMessage(\"We couldn't confirm the trip update. Refresh active trips before trying again.\")",
  "if(isCurrent()&&button.isConnected)",
  'next==="in_progress"',
  'next==="completed"',
  'if(next==="in_progress")',
  'if(!/^\\d{6}$/.test(pickupCode))',
  'db.rpc("driver_update_trip_status"'
]) requireText(driverTripActions, value, "driver trip action recovery invariant: " + value);

// Driver must be confirmed offline by the server before local GPS sharing
// is stopped; a failed availability request must not strand an online driver.
const driverAvailability = section(
  'document.getElementById("toggleDriverAvailability").onclick = async () => {',
  'if (driver.is_available) await loadDriverOpenBookings();',
  "driver availability action"
);
requireText(driverAvailability, "const wasAvailable=driver.is_available===true;", "capture prior driver availability");
const availabilityRpc=driverAvailability.indexOf('db.rpc("driver_set_availability"');
const stopPresence=driverAvailability.indexOf("if(wasAvailable)await timovoStopDriverPresence();");
if(availabilityRpc<0||stopPresence<0||stopPresence<availabilityRpc)throw new Error("Driver GPS sharing must stop only after the server confirms offline status.");
requireText(driverAvailability, "if (error) {", "availability failure handling");
requireText(driverAvailability, "if(!isCurrentAction())return;", "availability workspace guard");
requireText(driverAvailability, 'if(!data||typeof data.is_available!=="boolean"||data.is_available===wasAvailable)', "availability must verify the returned server state");
const availabilityConfirmation=driverAvailability.indexOf('data.is_available===wasAvailable');
if(availabilityConfirmation<0||stopPresence<availabilityConfirmation)throw new Error("Driver GPS sharing must not stop before the returned offline state is verified.");
requireText(driverAvailability, 'await loadDriverDashboard();', "availability mismatch must refresh the authoritative driver state");

// Manual driver GPS sharing must be restricted to the active driver workspace
// and recover visibly from unexpected failures without touching stale controls.
const driverLocationToggle = section(
  "locationShareButton.onclick=async()=>{",
  'document.getElementById("toggleDriverAvailability").onclick = async () => {',
  "driver location sharing toggle"
);
for (const value of [
  'if(locationShareButton.disabled||!dashboardIsCurrent()||currentUser?.id!==driver.id||window.timovoAccountRole!=="driver")return;',
  "locationShareButton.disabled=true;",
  "catch(error){",
  "Location sharing could not be changed. Check your connection and try again.",
  'window.timovoAccountRole==="driver"&&locationShareButton.isConnected)locationShareButton.disabled=false',
  "locationShareButton.setAttribute('aria-pressed',String(active));"
]) requireText(driverLocationToggle, value, "driver location sharing invariant: " + value);

// Voice recordings must not be silently uploaded when the user backgrounds TIMOVO.
const tripChat=section(
  "async function renderTripChat(container,bookingId){",
  "async function startTripPayment(",
  "trip chat voice recording privacy"
);
const chatSendCleanup=tripChat.slice(tripChat.indexOf("send.onclick=async()=>{"),tripChat.indexOf("\n await load();",tripChat.indexOf("send.onclick=async()=>{")));
requireText(chatSendCleanup,"if(!isChatCurrent()||!container.isConnected)return;","trip chat send cleanup must ignore stale account or removed-card responses");
requireText(chatSendCleanup,"send.dataset.sending=\"false\";","trip chat send cleanup must restore the send state for the current card");
for(const value of [
  "const handleChatOnline=()=>{",
  'chatStatus.textContent="Connection restored. Checking for new messages…";',
  "void load();",
  "const handleChatOffline=()=>{",
  'chatStatus.textContent="You\'re offline. Your messages remain on this screen; TIMOVO will check for new messages when connection returns.";'
]) requireText(tripChat,value,"trip chat network recovery: "+value);
requireText(tripChat,'window.addEventListener("online",handleChatOnline);',"trip chat must listen for reconnection");
requireText(tripChat,'window.addEventListener("offline",handleChatOffline);',"trip chat must explain offline state");
requireText(tripChat,'window.removeEventListener("online",handleChatOnline);',"trip chat must remove online listener when card is removed");
requireText(tripChat,'window.removeEventListener("offline",handleChatOffline);',"trip chat must remove offline listener when card is removed");
requireText(tripChat,'const handleChatVisibility=()=>{',"trip chat must refresh when the app returns to foreground");
requireText(tripChat,'document.visibilityState==="visible"&&isChatCurrent()&&container.isConnected',"foreground refresh must be scoped to the current chat");
requireText(tripChat,'window.addEventListener("visibilitychange",handleChatVisibility);',"trip chat must listen for foreground resume");
requireText(tripChat,'window.removeEventListener("visibilitychange",handleChatVisibility);',"trip chat must clean up foreground listener");
for(const value of [
  "let voiceRecorder=null,voiceStream=null,voiceChunks=[],voiceLimitTimer=null,voiceBusy=false,discardVoiceOnStop=false;",
  "const stopBackgroundVoiceRecording=()=>{",
  "if(!active||!document.hidden||voiceRecorder?.state!==\"recording\")return;",
  "discardVoiceOnStop=true;",
  "document.addEventListener(\"visibilitychange\",stopBackgroundVoiceRecording)",
  "voiceRecorder.onerror=()=>{discardVoiceOnStop=true;voiceChunks=[];",
  "if(discardVoiceOnStop){",
  "Recording stopped because TIMOVO went into the background. Nothing was sent.",
  "document.removeEventListener(\"visibilitychange\",stopBackgroundVoiceRecording);"
]) requireText(tripChat,value,"background voice recording privacy: "+value);
const discardAt=tripChat.indexOf("if(discardVoiceOnStop){");
const blobAt=tripChat.indexOf("const blob=new Blob(voiceChunks");
const uploadAt=tripChat.indexOf('.upload(objectPath,blob');
if(discardAt<0||blobAt<0||uploadAt<0||discardAt>blobAt||blobAt>uploadAt){
  throw new Error("Background voice recording must be discarded before blob creation or upload.");
}
const passengerCancelActions=section(
  "async function loadBookingsInternal(loadId){",
  "db.auth.onAuthStateChange",
  "passenger cancellation actions"
);
requireText(passengerCancelActions, "if(!isCurrentPassengerLoad()||cancelAssigned.disabled)return;", "assigned-trip cancellation must prevent duplicate taps");
requireText(passengerCancelActions, "if(!isCurrentPassengerLoad()||cancel.disabled)return;", "pending-booking cancellation must prevent duplicate taps");
requireText(passengerCancelActions, 'db.rpc("customer_cancel_assigned_booking"', "assigned-trip cancellation must use the guarded server action");
requireText(passengerCancelActions, 'db.rpc("customer_cancel_pending_booking"', "pending-booking cancellation must use the guarded server action");
requireText(passengerCancelActions, 'cancellation_reason,cancelled_by,cancelled_at,created_at', "passenger history must fetch the cancellation actor and timestamp");
requireText(passengerCancelActions, 'item.cancelled_by===currentUser?.id?"Cancelled by: You"', "passenger history must identify a passenger cancellation");
requireText(passengerCancelActions, 'item.cancelled_by===item.driver_id?"Cancelled by: Your assigned driver"', "passenger history must identify an assigned-driver cancellation");
requireText(passengerCancelActions, 'item.cancelled_at', "passenger history must display the server-recorded cancellation time");
requireText(passengerCancelActions, 'No cancellation reason was recorded.', "passenger history must handle missing cancellation reasons honestly");


const passengerOfferActions=section(
  "async function loadBookingsInternal(loadId){",
  "function statusMessage(",
  "passenger driver-offer actions"
);
requireText(passengerOfferActions, 'const {data:acceptData,error:acceptError}=await db.rpc("customer_accept_driver_offer"', "driver acceptance must inspect the RPC confirmation payload");
requireText(passengerOfferActions, 'acceptData.status!=="accepted"||acceptData.offer_id!==offer.id', "driver acceptance must confirm the expected accepted offer");
requireText(passengerOfferActions, 'let driverSummary=offerSummaries.get(offer.id)||null;', "driver summary must be mutable while its async lookup is pending");
requireText(passengerOfferActions, 'const updateOfferEligibility=()=>{', "late driver eligibility results must update the existing accept control");
requireText(passengerOfferActions, 'offerSummaries.set(offer.id,summary);', "successful driver eligibility lookup must be cached for the offer");
requireText(passengerOfferActions, 'updateOfferEligibility();', "driver eligibility lookup must refresh the accept state");
requireText(passengerOfferActions, 'Checking driver status…', "cold-load fare acceptance must show a checking state");
requireText(passengerOfferActions, 'acceptanceNeedsRefresh=true;', "failed acceptance must require a fresh status check before retry");
requireText(passengerOfferActions, 'accept.textContent="Refresh to check availability";', "a raced or failed acceptance must not re-enable a stale offer");
requireText(passengerOfferActions, 'accept.setAttribute("aria-label",offerEligible', "fare acceptance state must be accessible to screen readers");
requireText(passengerOfferActions, 'accept.textContent=offerEligible?"Accept this driver and fare":blockedLabel;', "passengers must explicitly accept the driver's quoted fare");
requireText(passengerOfferActions, 'const {data:declineData,error:declineError}=await db.rpc("customer_decline_driver_offer",{p_offer_id:offer.id});', "passenger decline must use the protected decline RPC");
requireText(passengerOfferActions, 'declineData.status!=="rejected"||declineData.offer_id!==offer.id', "passenger decline must verify the exact rejected offer");
requireText(passengerOfferActions, 'Fare offer declined. Your booking remains open for other driver offers.', "declining one fare must leave the booking open for other drivers");
requireText(passengerOfferActions, 'This will not cancel your booking or affect other pending driver offers.', "decline confirmation must distinguish an offer decline from booking cancellation");
requireText(passengerOfferActions, 'accept.disabled=true;accept.textContent="Accepting offer…";', "acceptance must lock the button while the server decides the assignment");
requireText(passengerOfferActions, 'acceptData.status!=="accepted"||acceptData.offer_id!==offer.id', "passenger must verify the exact offer was accepted before showing assignment success");
requireText(passengerOfferActions, 'assignmentConfirmed=true;', "assignment success must only be recorded after server confirmation");
requireText(passengerOfferActions, 'accept.textContent="Driver assigned";', "confirmed acceptance must clearly show the assigned-driver state");
requireText(passengerOfferActions, 'accept.textContent="Refresh to check availability";', "uncertain acceptance must prevent duplicate taps until booking status is refreshed");
requireText(passengerOfferActions, 'customer_get_driver_offer_summary', "passenger acceptance must re-check driver eligibility from the server");
requireText(passengerOfferActions, 'updateOfferEligibility();', "acceptance control must refresh after driver eligibility is loaded");
requireText(passengerOfferActions, 'if(!isCurrentPassengerLoad()||accept.disabled)return;', "acceptance must ignore stale account loads and repeated taps");
requireText(passengerOfferActions, 'if(!isCurrentPassengerLoad()||decline.disabled)return;', "decline must ignore stale account loads and repeated taps");
if(passengerOfferActions.includes("customer_counter_driver_offer")||passengerOfferActions.includes("customer_negotiate_driver_offer")){
  throw new Error("Passenger fare workflow must not expose bargaining or counter-offer actions.");
}


// Notification subscriptions must reconcile missed events when Realtime
// reconnects, including after iOS suspends the page in the background.
const notificationRealtime = section(
  "let notificationsRealtimeChannel=null;",
  "async function loadNotifications()",
  "notification Realtime recovery"
);
requireText(notificationRealtime, 'else if(status==="SUBSCRIBED"){', "notification reconnect must be handled explicitly");
requireText(notificationRealtime, "if(isCurrent())void loadNotificationsInternal();", "notification reconnect must fetch missed notifications");
requireText(notificationRealtime, "let notificationsFallbackTimer=null;", "notification fallback timer must be tracked for cleanup");
requireText(notificationRealtime, "notificationsFallbackTimer=setInterval(()=>{", "notifications must have a periodic database fallback");
requireText(notificationRealtime, "},30000);", "notification fallback must run at a bounded 30-second cadence");
requireText(notificationRealtime, "currentUser.id!==notificationsFallbackUserId", "notification fallback must be scoped to its originating account");
requireText(notificationRealtime, 'window.addEventListener("online"', "notification refresh must run when network connectivity returns");
requireText(notificationRealtime, 'window.addEventListener("offline"', "notification panel must explain when the device loses connectivity");
requireText(notificationRealtime, 'notificationConnectionStatus', "notification panel must expose an accessible connection status");
requireText(notificationRealtime, "You're offline. Notifications will refresh when your connection returns.", "offline notification status must explain the recovery behavior");
requireText(notificationRealtime, "Connection restored. Checking for missed notifications…", "reconnection must visibly announce notification reconciliation");
requireText(notificationRealtime, "Live updates are temporarily unavailable. TIMOVO will keep checking while the app is open.", "Realtime failure must explain the foreground fallback honestly");
requireText(notificationRealtime, 'document.addEventListener("visibilitychange"', "notification refresh must run when the app returns to foreground");
requireText(notificationRealtime, "async function recoverNotificationsRealtime(expectedUserId){", "foreground recovery must force a fresh notification channel");
requireText(notificationRealtime, "void recoverNotificationsRealtime(expectedUserId);", "online and foreground events must invoke notification channel recovery");
requireText(notificationRealtime, "const recoveryId=++notificationsRealtimeSyncSequence;", "notification recovery must invalidate stale channel subscription attempts");
requireText(notificationRealtime, "await loadNotificationsInternal();", "notification recovery must reconcile database notifications before resubscribing");
requireText(html, "notificationsFallbackUserId=null;", "notification fallback ownership must be cleared on account change and sign-out");
requireText(html, "if(notificationsFallbackTimer){clearInterval(notificationsFallbackTimer);notificationsFallbackTimer=null;}", "notification fallback timer must be cleared on account change and sign-out");

// Express and Logistics bookings must collect recipient/package details and
// keep an append-only, participant-readable delivery tracking history.
const deliveryMigration = fs.readFileSync("supabase/migrations/20261218010000_add_express_logistics_delivery_tracking.sql", "utf8");
for (const value of [
  "ADD COLUMN IF NOT EXISTS recipient_name text",
  "ADD COLUMN IF NOT EXISTS recipient_phone text",
  "ADD COLUMN IF NOT EXISTS package_description text",
  "ADD COLUMN IF NOT EXISTS package_category text",
  "ADD COLUMN IF NOT EXISTS package_weight_kg numeric(8,2)",
  "ADD COLUMN IF NOT EXISTS delivery_instructions text",
  "CREATE TABLE IF NOT EXISTS public.delivery_tracking_events",
  "proof_object_path text",
  "INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)",
  "VALUES ('delivery-proof', 'delivery-proof', false, 5242880",
  '"Delivery participants read proof files"',
  '"Assigned delivery drivers upload proof files"',
  "bucket_id = 'delivery-proof'",
  "b.driver_id = (SELECT auth.uid())",
  "REVOKE ALL ON TABLE public.delivery_tracking_events FROM PUBLIC, anon, authenticated",
  "ALTER TABLE public.delivery_tracking_events ENABLE ROW LEVEL SECURITY",
  '"Delivery participants read tracking events"',
  '"Assigned delivery drivers record tracking events"',
  "actor_id = (SELECT auth.uid())",
  "b.driver_id = (SELECT auth.uid())",
  "b.service_type IN ('express','logistics')",
  "FOR UPDATE",
  "Invalid delivery tracking transition",
  "Express and Logistics bookings require valid recipient and package details",
  "NEW.recipient_phone !~",
  "A proof-of-delivery image is required before marking a parcel delivered",
  "The proof-of-delivery file could not be verified",
  "GRANT SELECT, INSERT ON TABLE public.delivery_tracking_events TO authenticated"
]) requireText(deliveryMigration, value, "secure Express/Logistics delivery schema invariant: " + value);
for (const eventType of ["picked_up","in_transit","delivery_attempted","delivered","failed_delivery"]) {
  requireText(deliveryMigration, "'" + eventType + "'", "delivery tracking event type: " + eventType);
}
requireText(html, 'id="deliveryDetails"', "passenger delivery details form");
for (const id of ["recipientName","recipientPhone","packageCategory","packageDescription","packageWeight","deliveryInstructions"]) {
  requireText(html, 'id="' + id + '"', "delivery form field: " + id);
}
requireText(html, 'const needsDelivery=selectedService==="express"||selectedService==="logistics";', "delivery fields shown only for courier services");
requireText(html, 'field.required=needsDelivery;', "required parcel details for Express and Logistics");
requireText(html, 'const deliveryFields=selectedService==="express"||selectedService==="logistics";', "delivery booking input validation");
requireText(html, "recipient_name:deliveryFields?recipientName:null", "recipient details persisted to booking");
requireText(html, "package_description:deliveryFields?packageDescription:null", "package description persisted to booking");
requireText(html, "function renderDriverDeliveryPanel(card,trip,delivery,isCurrent,refresh){", "driver delivery milestone controls");
requireText(html, 'db.storage.from("delivery-proof").upload(proofPath,file', "private proof-of-delivery upload");
requireText(html, 'db.from("delivery_tracking_events").insert({', "driver delivery event persistence");
requireText(html, 'actor_id:currentUser.id,event_type:eventType', "driver identity attribution for delivery events");
requireText(html, 'if(delivery.delivery_status==="awaiting_pickup")action("picked_up"', "driver parcel pickup action");
requireText(html, 'action("delivered","Complete delivery · upload proof",true)', "delivery completion requires proof upload");
requireText(html, 'deliveryRequestById=new Map()', "driver package summary lookup before fare quote");
requireText(html, 'parcelRequest.package_description', "driver sees package summary before quoting");
requireText(html, 'historyButton.addEventListener("click",loadDeliveryHistory)', "driver timeline loads only after an explicit action");
requireText(html, '.eq("booking_id",trip.id).order("created_at",{ascending:false}).limit(30)', "driver timeline has an independent bounded query per delivery");
requireText(html, '.eq("booking_id",item.id).order("created_at",{ascending:false}).limit(30)', "passenger timeline has an independent bounded query per delivery");
requireText(html, "historyRequestInProgress", "driver timeline prevents duplicate requests");
requireText(html, 'confirmedEvent=existingEvent', "proof-backed delivery writes reconcile an uncertain insert response");
requireText(html, 'The proof image uploaded, but its delivery update is not confirmed.', "proof upload failure recovery tells drivers to check before retrying");
requireText(deliveryMigration, "SET delivery_status = v_next_status", "tracking event atomically updates delivery status");

const cancellationNotificationMigration = fs.readFileSync("supabase/migrations/20261217040000_correct_cancellation_notification_attribution.sql", "utf8");
requireText(cancellationNotificationMigration, "new.cancelled_by = new.customer_id", "cancellation notification migration must identify passenger cancellations from the recorded actor");
requireText(cancellationNotificationMigration, "new.cancelled_by = new.driver_id", "cancellation notification migration must identify assigned-driver cancellations from the recorded actor");
requireText(cancellationNotificationMigration, "No reason was recorded.", "cancellation notification migration must not invent a passenger cancellation reason");
requireText(cancellationNotificationMigration, "'Request no longer available'", "dispatch cancellation notification must use neutral wording");
requireText(cancellationNotificationMigration, "'TIMOVO support'", "unknown non-null cancellation actors must be identified without blaming the passenger");
requireText(cancellationNotificationMigration, "already_sent.notification_type = 'driver_booking_cancelled'", "dispatch cancellation notification migration must preserve duplicate prevention");
requireText(cancellationNotificationMigration, "WHEN new.cancelled_by IS NOT NULL THEN 'TIMOVO support'", "unknown recorded cancellation actors must be attributed to support");
requireText(cancellationNotificationMigration, "ELSE 'an unrecorded source'", "missing cancellation actors must not be guessed");
requireText(cancellationNotificationMigration, "'your assigned driver'", "passenger cancellation copy must identify a driver cancellation accurately");
requireText(cancellationNotificationMigration, "'the passenger'", "driver cancellation copy must identify a passenger cancellation accurately");
requireText(cancellationNotificationMigration, "'This trip was cancelled by ' || v_driver_actor", "assigned driver must receive actor-specific cancellation copy");
requireText(cancellationNotificationMigration, "'Your booking was cancelled by ' || v_customer_actor", "passenger must receive actor-specific cancellation copy");
requireText(cancellationNotificationMigration, "recipients.user_id IS DISTINCT FROM new.driver_id", "assigned driver must not receive a duplicate open-request cancellation notice");
requireText(cancellationNotificationMigration, "new.cancelled_by = new.customer_id", "both notification functions must use the database-recorded cancellation actor");
requireText(cancellationNotificationMigration, "trg_notify_booking_status_change", "cancellation migration must fail closed if the passenger/assigned-driver status trigger is missing");
requireText(cancellationNotificationMigration, "trg_notify_drivers_when_booking_becomes_unavailable", "cancellation migration must fail closed if the dispatch cancellation trigger is missing");
requireText(cancellationNotificationMigration, "RAISE EXCEPTION", "cancellation migration must stop rather than silently replacing unused functions");
requireText(cancellationNotificationMigration, "p.proname = 'notify_booking_status_change'", "status trigger must be wired to the expected notification function");
requireText(cancellationNotificationMigration, "p.proname = 'notify_drivers_when_booking_becomes_unavailable'", "dispatch trigger must be wired to the expected notification function");
requireText(cancellationNotificationMigration, "SECURITY DEFINER", "notification trigger functions must retain their privileged database execution model");
requireText(cancellationNotificationMigration, "SET search_path TO ''", "notification trigger functions must use an empty search path");
requireText(cancellationNotificationMigration, "EXCEPTION WHEN OTHERS", "dispatch cancellation notification failure must not roll back a valid cancellation");
requireText(cancellationNotificationMigration, "RAISE WARNING", "non-blocking notification failures must remain visible to database operators");
requireText(cancellationNotificationMigration, "c.relname = 'bookings'", "trigger wiring guards must target the bookings table");
requireText(cancellationNotificationMigration, "JOIN pg_catalog.pg_namespace pn ON pn.oid = p.pronamespace", "trigger guard must verify the notification function schema");
requireText(cancellationNotificationMigration, "pn.nspname = 'public'", "trigger guard must reject same-named functions outside the public schema");
requireText(cancellationNotificationMigration, "t.tgenabled <> 'D'", "trigger guard must reject disabled notification triggers");

requireText(cancellationNotificationMigration, "t.tgname = 'trg_notify_booking_status_change'", "migration must validate the exact passenger/assigned-driver trigger name");
requireText(cancellationNotificationMigration, "t.tgname = 'trg_notify_drivers_when_booking_becomes_unavailable'", "migration must validate the exact dispatch trigger name");




// Cancellation notification text must not falsely attribute a dispatch cancellation to the passenger.
const notificationRenderer=section(
  "async function loadNotificationsInternal() {",
  "async function syncNotificationsRealtime(){",
  "notification renderer"
);
requireText(notificationRenderer, 'n.notification_type==="driver_booking_cancelled"?"Request no longer available"', "dispatch cancellation title must be neutral");
requireText(notificationRenderer, 'n.notification_type==="driver_booking_cancelled"?(n.body||"").replace(/^This booking is no longer available\\.\\s*/i,"This request is no longer available. ")', "dispatch cancellation body must use neutral wording");
requireText(notificationRenderer, 'n.notification_type==="trip_cancelled"', "assigned cancellation must be distinguished from open-request cancellation");
requireText(notificationRenderer, "await loadDriverCompletedTrips();", "cancelled assigned-trip notification must load trip history");
requireText(notificationRenderer, 'getElementById("driverCompletedTrips")', "cancelled assigned-trip notification must target its history record");
requireText(passengerOfferActions, 'const {data:declineData,error:declineError}=await db.rpc("customer_decline_driver_offer"', "fare decline must inspect the RPC confirmation payload");
requireText(passengerOfferActions, 'declineData.status!=="rejected"||declineData.offer_id!==offer.id', "fare decline must confirm the expected rejected offer");

const driverHistorySection=section(
  "async function loadDriverCompletedTrips(){",
  "async function renderTripCounterpartProfile(",
  "driver completed and cancelled trip history"
);
requireText(driverHistorySection, 'eq("driver_id",driverId).eq("status","cancelled")', "driver cancellation history must be limited to trips assigned to the signed-in driver");
requireText(driverHistorySection, 'id,customer_id,service_type,pickup,destination,city,state,journey_type,destination_city,destination_state,cancellation_reason,cancelled_by,cancelled_at,created_at', "driver cancellation history must retrieve passenger identity, reason, actor and timestamp");
requireText(driverHistorySection, 'Cancelled assigned trips', "driver cancellation history must be visibly separated from completed trips");
requireText(driverHistorySection, 'trip.cancelled_by===driverId?"Cancelled by: You"', "driver history must identify a driver cancellation");
requireText(driverHistorySection, 'trip.cancelled_by&&trip.cancelled_by===trip.customer_id?"Cancelled by: Passenger"', "driver history must identify passenger cancellations from the booking owner ID");
requireText(driverHistorySection, 'Cancelled by: Authorised TIMOVO operator', "driver history must distinguish an authorised operator cancellation");
requireText(driverHistorySection, 'trip.cancelled_at', "driver history must display the recorded cancellation time");
requireText(driverHistorySection, 'These are not completed trips and are not included in earnings totals.', "cancelled trips must not be presented as completed or earnings-generating trips");

const driverActiveTripActions=section(
  "async function loadDriverActiveTrips()",
  "function bookingVehicleCategory(",
  "driver active-trip actions"
);
requireText(driverActiveTripActions, 'data:cancelData,error:cancelError}=await db.rpc("driver_cancel_assigned_booking"', "driver cancellation must inspect its confirmation payload");
requireText(driverActiveTripActions, 'cancelData.status!=="cancelled"||cancelData.booking_id!==trip.id', "driver cancellation must confirm the expected booking");
requireText(driverActiveTripActions, 'updateData?.ok!==true||updateData.booking_id!==trip.id||updateData.status!==next', "driver trip progression must confirm the expected booking and next status");
const driverFareOfferActions=section(
  "async function loadDriverOpenBookingsInternal()",
  "function statusMessage(",
  "driver fare-offer actions"
);
requireText(driverFareOfferActions, 'data: offerId, error: insertError } = await db.rpc("driver_submit_fare_offer"', "driver fare offer must inspect the returned offer ID");
requireText(driverFareOfferActions, 'typeof offerId!=="string"', "driver fare offer must reject a missing confirmation ID");
requireText(driverFareOfferActions, 'if(insertError?.code==="23505")', "fare offer error handling must tolerate a missing RPC error object");
requireText(driverFareOfferActions, 'p_offered_fare: amount,', "driver must submit the fare they entered");
requireText(driverFareOfferActions, 'p_minimum_fare: amount,', "driver fare must not be silently reduced below their chosen quote");
requireText(driverFareOfferActions, 'p_vehicle_id: vehicleSelect.value', "driver fare must be tied to the selected approved vehicle");
requireText(driverFareOfferActions, 'amount < 100', "driver fare must reject amounts below the minimum");
requireText(driverFareOfferActions, '"Your quoted fare: ₦"+amount.toLocaleString("en-NG")', "driver must review the exact fare before sending");
requireText(driverFareOfferActions, "The passenger will see your selected vehicle and quoted fare.", "fare review must tell drivers what the passenger will see");
requireText(driverFareOfferActions, "Assignment happens only after passenger acceptance.", "sending a quote must not assign a trip before passenger acceptance");


// The official support inbox must be reachable from public and signed-in support surfaces.
const officialSupportEmail = "timovo.official@gmail.com";
for (const [label, snippet] of [
  ["public footer", '<footer>© 2026 TIMOVO · Every Move, Elevated. · Nationwide location directory; service activates area by area<br><span style="display:inline-block;margin-top:7px">Official support: <a href="mailto:timovo.official@gmail.com?subject=TIMOVO%20Support%20Request"'],
  ["account safety support", '<a href="mailto:timovo.official@gmail.com?subject=TIMOVO%20Support%20Request" style="font-weight:800;color:#52752f">timovo.official@gmail.com</a>'],
  ["support centre", 'Prefer email? <a href="mailto:timovo.official@gmail.com?subject=TIMOVO%20Support%20Request"'],
  ["driver recruitment", '<p class="muted">Driver recruitment questions? Email <a href="mailto:timovo.official@gmail.com?subject=TIMOVO%20Driver%20Enquiry"']
]) {
  if (!html.includes(snippet)) throw new Error("Official support email missing from " + label);
}
if ((html.match(/mailto:timovo\.official@gmail\.com/g) || []).length < 4) throw new Error("Official support email must be linked from public and account support surfaces.");

// Express/Logistics passenger tracking must remain optional until its additive migration is present.
const passengerDeliverySection=section(
  "async function loadBookingsInternal(loadId){",
  "function statusMessage(",
  "passenger Express/Logistics delivery history"
);
for(const value of [
  'const courierBookingIds=data.filter(item=>["express","logistics"].includes(item.service_type)).map(item=>item.id);',
  'select("id,recipient_name,recipient_phone,package_description,package_category,package_weight_kg,delivery_instructions,delivery_status")',
  "deliveryTrackingAvailable=true;",
  'timelineButton.addEventListener("click",loadDeliveryActivity)',
  '.eq("booking_id",item.id).order("created_at",{ascending:false}).limit(30)',
  "timelineRequestInProgress",
  "let timelineRequestInProgress=false,timelineElement=null;",
  "if(timelineElement?.isConnected)timelineElement.remove();",
  "timelineElement=timeline;",
  'timelineButton.textContent="Refresh delivery activity";',
  'if(event.proof_object_path&&event.event_type==="delivered"){',
  'createSignedUrl(event.proof_object_path,300)',
  'if(!isCurrentPassengerLoad()||!proof.isConnected)return;',
  'image.referrerPolicy="no-referrer";',
  'image.alt="Private proof-of-delivery image";',
  "proofBusy"
]) requireText(passengerDeliverySection,value,"passenger delivery tracking invariant: "+value);
if(passengerDeliverySection.includes("getPublicUrl(")||passengerDeliverySection.includes("createPublicUrl(")){
  throw new Error("Passenger proof-of-delivery display must never create a public storage URL.");
}

// Driver delivery controls must only advance supported milestones, require a
// confirmation for handovers, and require a proof image for delivery completion.
const driverDeliverySection=section(
  "function renderDriverDeliveryPanel(",
  "async function loadDriverActiveTripsInternal(",
  "driver Express/Logistics delivery controls"
);
for(const value of [
  'if(delivery.delivery_status==="awaiting_pickup")action("picked_up","Confirm parcel picked up");',
  'if(["picked_up","delivery_attempted"].includes(delivery.delivery_status))action("in_transit","Resume parcel in transit");',
  'if(["picked_up","in_transit"].includes(delivery.delivery_status))action("delivery_attempted","Record delivery attempt");',
  'action("delivered","Complete delivery · upload proof",true)',
  'action("failed_delivery","Mark delivery unsuccessful")',
  'const confirmationPanel=document.createElement("section")',
  "const showConfirmation=(eventType,label,file=null,requiresNote=false)=>",
  "Confirm delivery and upload proof",
  'db.storage.from("delivery-proof").upload(proofPath,file',
  'db.from("delivery_tracking_events").insert({',
  'if(!isCurrent())return;',
  'if(error||!savedEvent?.id)',
  'status.setAttribute("role","status");',
  'status.setAttribute("aria-live","polite");',
  "let deliveryUpdateInProgress=false;",
  "if(!isCurrent()||deliveryUpdateInProgress)return;",
  "controls.forEach(control=>control.disabled=true);",
  "controls.forEach(control=>{if(control.isConnected)control.disabled=false;});",
  "if(!token&&window.crypto?.getRandomValues){",
  "window.crypto.getRandomValues(bytes);",
  'proofPath=trip.id+"/"+token+"."+ext;',
  'if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(token)){'
]) requireText(driverDeliverySection,value,"driver delivery milestone invariant: "+value);

// Database-side controls are the authority: an assigned driver must be active,
// delivered events require a real private proof object, and proof access is
// restricted to booking participants.
const deliverySecurityMigration=fs.readFileSync(
  "supabase/migrations/20261218010000_add_express_logistics_delivery_tracking.sql",
  "utf8"
);
for(const value of [
  "VALUES ('delivery-proof', 'delivery-proof', false, 5242880",
  'CREATE POLICY "Delivery participants read tracking events"',
  'b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid())',
  'CREATE POLICY "Assigned delivery drivers record tracking events"',
  'actor_id = (SELECT auth.uid())',
  'b.driver_id = (SELECT auth.uid())',
  "b.status IN ('accepted','arrived','in_progress')",
  "OR NEW.package_category IS NULL",
  "IF NEW.event_type = 'delivered' AND NEW.proof_object_path IS NULL THEN",
  "The proof-of-delivery file could not be verified",
  'CREATE POLICY "Delivery participants read proof files"',
  "AND b.delivery_status = 'delivered'",
  "e.event_type = 'delivered'",
  "e.proof_object_path = storage.objects.name",
  'CREATE POLICY "Assigned delivery drivers upload proof files"',
  "REVOKE ALL ON FUNCTION public.timovo_apply_delivery_tracking_event() FROM PUBLIC, anon, authenticated;"
]) requireText(deliverySecurityMigration,value,"delivery database security invariant: "+value);


// Admin, Driver and Passenger workspaces must keep compact spacing on phones
// without shrinking tap targets or removing desktop layout rules.
const compactRoleWorkspaceStyle=section(
  '<style id="timovo-role-workspace-compact">',
  '</style>',
  'compact role workspace styles'
);
for(const value of [
  '#adminDashboard,#driverDashboard,#passengerBookingsPanel',
  '#adminDashboard .ct-main{padding:12px!important}',
  '#driverDashboard #driverApplication form',
  '#passengerBookingsPanel #passengerAiPanel',
  '#passengerLiveAvailability',
  '@media(max-width:760px)',
  '@media(max-width:390px)',
  'min-height:132px!important'
]) requireText(compactRoleWorkspaceStyle,value,"compact role workspace spacing invariant: "+value);
if(compactRoleWorkspaceStyle.includes('button{min-height:')||compactRoleWorkspaceStyle.includes('input{height:')){
  throw new Error("Compact workspace styles must not globally shrink mobile tap targets.");
}
// Delivery tracking must remain readable and tappable on narrow phone screens.
const deliveryMobileStyle=section(
  '<style id="timovo-delivery-mobile-ux">',
  '</style>',
  'delivery mobile UX styles'
);
for(const value of [
  '.timovo-passenger-delivery-progress,.timovo-driver-delivery-panel',
  'overflow-wrap:anywhere',
  '.timovo-passenger-delivery-progress img{max-width:100%;height:auto}',
  '.timovo-driver-delivery-panel button{min-height:44px',
  '@media(max-width:560px)',
  'font-size:14px!important'
]) requireText(deliveryMobileStyle,value,"delivery mobile UX invariant: "+value);

// A deploy preview uses the live Supabase project, so every interactive
// account/booking entry point must be visibly disabled before the UI is used.
// Keep this guard limited to non-production preview hostnames.
const previewGuard=section(
  "const PREVIEW_HOST = window.location.hostname;",
  "let currentUser = null;",
  "development preview safety guard"
);
for(const value of [
  'PREVIEW_HOST.startsWith("deploy-preview-")',
  'PREVIEW_HOST.endsWith(".timovo.pages.dev") && PREVIEW_HOST !== "timovo.pages.dev"',
  'if(IS_DEPLOY_PREVIEW){',
  'Development preview only',
  'This preview currently points to the live TIMOVO database.',
  'Do not enter account details.',
  '.timovo-public-actions button, .timovo-partner-link button, #publicSignIn, #account input, #account button, #account select, #account textarea',
  'control.disabled=true;',
  'control.setAttribute("aria-disabled","true");'
]) requireText(previewGuard,value,"live-database preview safety invariant: "+value);
if(!previewGuard.includes('if(IS_DEPLOY_PREVIEW){')) {
  throw new Error("Preview read-only controls must only be disabled inside the non-production preview guard.");
}
if(!html.includes('if(IS_DEPLOY_PREVIEW){message("authMessage","Development preview only. Sign-in is disabled here.");return;}')||
   !html.includes('if(IS_DEPLOY_PREVIEW){message("authMessage","Development preview only. Account registration is disabled here; please do not enter account details.");return;}')) {
  throw new Error("Sign-in and registration handlers must independently fail closed on previews.");
}

console.log("PASS: profile restore, photo upload persistence, profile save, passenger booking, driver trip, notification, weekly-goal and support workspace isolation, and preview read-only safety, booking, Express/Logistics tracking, private proof access, and delivery database security checks.");
