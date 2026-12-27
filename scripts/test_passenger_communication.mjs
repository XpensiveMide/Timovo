import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const start=html.indexOf("async function renderTripChat(container,bookingId)");
const end=html.indexOf("\n\nasync function startTripPayment",start);
assert.ok(start>=0&&end>start,"Trip chat component must exist");
const chat=html.slice(start,end);

assert.match(chat,/db\.from\("trip_messages"\)\.select\("id,sender_id,body,created_at"\)/);
assert.match(chat,/db\.from\("trip_messages"\)\.insert\(\{booking_id:bookingId,sender_id:chatUserId,body\}\)/);
assert.match(chat,/db\.channel\("trip-chat-"\+bookingId\)/);
assert.match(chat,/setInterval\([\s\S]*?20000\)/);
assert.match(chat,/Live updates are temporarily disconnected/);
assert.match(chat,/trip-voice-notes/);
assert.match(chat,/createSignedUrl\(path,3600\)/);
assert.match(chat,/blob\.size>5242880/);
assert.match(chat,/setTimeout\([\s\S]*?60000\)/);
assert.match(chat,/getUserMedia\(\{audio:true\}\)/);
assert.match(chat,/stopVoiceTracks\(\)/);
assert.match(chat,/does not start a live voice or video call or reveal phone numbers/);
assert.doesNotMatch(chat,/RTCPeerConnection/);
console.log("Passenger two-way chat, private voice-note and honest calling capability checks passed.");
