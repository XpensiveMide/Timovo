import fs from "node:fs";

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
  "const maxSide=1200",
  'canvas.toBlob(resolve,"image/jpeg",0.88)',
  'new File([jpeg],"timovo-profile-photo.jpg",{type:"image/jpeg"',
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
  'db.storage.from("profile-photos").upload(path,uploadFile',
  '.update({avatar_url:data.publicUrl,updated_at:new Date().toISOString()})',
  '.eq("id",uploadUserId).select("id,avatar_url").maybeSingle()',
  "savedAvatar.id!==uploadUserId",
  "savedAvatar.avatar_url!==data.publicUrl",
  'db.auth.updateUser({data:{avatar_url:currentProfileAvatarUrl}})',
  "profilePhotoUploadInProgress=true"
]) requireText(photoUpload, value, "photo upload invariant: " + value);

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
  '.update({full_name,phone:normalizedPhone,avatar_url:avatarUrl,updated_at:new Date().toISOString()})',
  '.eq("id",profileUserId).select("id,full_name,phone,avatar_url").maybeSingle()',
  "savedProfile.id!==profileUserId",
  '(savedProfile.avatar_url||"")!==avatarUrl',
  'db.auth.updateUser({data:{full_name:savedProfile.full_name||full_name,phone:savedProfile.phone||normalizedPhone,avatar_url:currentProfileAvatarUrl}})'
]) requireText(profileSave, value, "profile save invariant: " + value);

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
  "if(isBookingSessionCurrent()&&submitButton?.isConnected)",
  "submitButton.disabled=false",
  "submitButton.textContent=originalButtonText"
]) requireText(booking, value, "booking invariant: " + value);
const driverOfferHandler = section(
  "function loadDriverOpenBookingsInternal()",
  "function statusMessage(text)",
  "driver fare offer submission"
);
for (const value of [
  'window.timovoAccountRole==="driver"',
  "const isCurrent=()=>loadId===latestDriverOpenBookingsLoad&&currentUser?.id===driverId&&window.timovoAccountRole==="+"\\"driver\\"",
  'db.rpc("driver_submit_fare_offer"',
  "if(!isCurrent())return;",
  "if(send.disabled)return;",
  "if(isCurrent()&&send.isConnected)",
  'send.textContent = "Send fare to passenger"'
]) requireText(driverOfferHandler, value, "driver fare offer workspace invariant: " + value);


// Passenger booking reads and every asynchronous follow-up must remain bound
// to the passenger workspace as well as the authenticated account.
const passengerBookings = section(
  "let latestPassengerBookingsLoad=0;",
  "async function verifyReturnedPayment(){",
  "passenger booking workspace isolation"
);
for (const value of [
  'window.timovoAccountRole==="passenger"',
  "const isCurrentPassengerLoad=()=>loadId===latestPassengerBookingsLoad",
  "if(!isCurrentPassengerLoad())return;",
  "if(!isCurrentPassengerLoad())return;",
  "if(!isCurrentPassengerLoad()||refreshBooking.disabled||!refreshBooking.isConnected)return;",
  "if(isCurrentPassengerLoad()&&refreshBooking.isConnected)",
  "const refreshLiveShareStatus=async()=>{",
  "if(!isCurrentPassengerLoad()||!liveStatus.isConnected)return;",
  "Sharing status could not be checked. You can still create a new link.",
  "if(!isCurrentPassengerLoad()||!createLiveLink.isConnected||createLiveLink.disabled)return;",
  "if(!isCurrentPassengerLoad()||!createLiveLink.isConnected)return;",
  "finally{if(isCurrentPassengerLoad()&&createLiveLink.isConnected)",
  "if(!isCurrentPassengerLoad()||!revokeLiveLink.isConnected||revokeLiveLink.disabled)return;",
  "if(!isCurrentPassengerLoad()||!revokeLiveLink.isConnected)return;",
  "finally{if(isCurrentPassengerLoad()&&revokeLiveLink.isConnected)"
]) requireText(passengerBookings, value, "passenger booking workspace invariant: " + value);

const tripPaymentHandler = section(
  "async function startTripPayment(bookingId,button){",
  "let passengerLocationRefreshSequence=0;",
  "trip payment workspace isolation"
);
for (const value of [
  'window.timovoAccountRole!=="passenger"',
  "const isCurrent=()=>currentUser?.id===expectedUserId",
  "if(!isCurrent())return;",
  "catch(error){if(isCurrent())message(",
  "finally{if(isCurrent()&&button.isConnected)"
]) requireText(tripPaymentHandler, value, "trip payment account isolation: " + value);

// Driver active-trip recovery and notification recovery must not write into
// another workspace after an asynchronous request is interrupted.
const driverTripLoader = section(
  "async function loadDriverActiveTrips()",
  "async function loadDriverActiveTripsInternal",
  "driver active-trip loader"
);
for (const value of [
  'window.timovoAccountRole==="driver"',
  "const isCurrentDriverLoad=()=>loadId===latestDriverActiveTripsLoad",
  "if(!isCurrentDriverLoad())return;"
]) requireText(driverTripLoader, value, "driver active-trip workspace invariant: " + value);

const notificationLoader = section(
  "async function loadNotifications()",
  "async function renderTripReview",
  "notification loader"
);
for (const value of [
  "const isCurrentNotificationContext=()=>!!userId",
  "window.timovoAccountRole===role",
  "if(!isCurrentNotificationContext())return;"
]) requireText(notificationLoader, value, "notification workspace invariant: " + value);
const notificationTripAction = section(
  "openTrip.onclick=async()=>{",
  "card.appendChild(openTrip);",
  "notification trip action context isolation"
);
requireText(notificationTripAction, "if(currentUser?.id!==uid||window.timovoAccountRole!==role)return;", "notification trip navigation must stop after a workspace switch");
requireText(notificationTripAction, "if(currentUser?.id===uid&&window.timovoAccountRole===role){", "notification trip errors must remain in the original workspace");
requireText(notificationTripAction, "if(currentUser?.id===uid&&window.timovoAccountRole===role&&openTrip.isConnected){", "notification trip controls must only recover in the original workspace");

// Passenger cancellation and refund controls must remain tied to the
// account/workspace that rendered the booking cards.
const passengerBookingActions = section(
  "async function loadBookingsInternal(loadId){",
  "async function loadBookings(){",
  "passenger booking action context isolation"
);
for (const value of [
  "submitRefund.onclick=async()=>{",
  "cancelAssigned.onclick=async()=>{",
  "cancel.onclick=async()=>{",
  "accept.onclick=async()=>{",
  "decline.onclick=async()=>{",
  "if(!isCurrentPassengerLoad())return;",
  "if(!isCurrentPassengerLoad())return;",
  "finally{if(isCurrentPassengerLoad()&&submitRefund.isConnected)",
  "if(isCurrentPassengerLoad()&&accept.isConnected&&!assignmentConfirmed)",
  "if(isCurrentPassengerLoad()&&decline.isConnected)",
]) requireText(passengerBookingActions, value, "passenger booking action isolation: " + value);

// Pickup credentials must only be fetched after arrival and verified driver
// plus exact assigned-vehicle checks; the driver must validate the six-digit PIN.
for (const value of [
  'if(item.status==="arrived"&&!identity.error&&identity.data?.verified===true&&identity.data?.vehicle_verified===true)',
  'db.rpc("customer_get_pickup_code",{p_booking_id:item.id})',
  'if(!pinError&&typeof pin?.pickup_code==="string"&&/^\\d{6}$/.test(pin.pickup_code))',
]) requireText(passengerBookingActions, value, "pickup-code safety invariant: " + value);

// Fare-offer UI must not display stale errors or submit after a workspace switch.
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
console.log("PASS: profile restore, photo upload persistence, profile save, passenger booking, driver trip, notification, weekly-goal and support workspace isolation, and booking regression checks.");
