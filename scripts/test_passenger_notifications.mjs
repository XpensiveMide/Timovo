import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const migration=fs.readFileSync(new URL("../supabase/migrations/20261227053000_index_unread_notifications.sql",import.meta.url),"utf8");
const start=html.indexOf("async function loadNotificationsInternal()");
const end=html.indexOf("\n\nlet notificationsRealtimeChannel",start);
assert.ok(start>=0&&end>start,"Notification loader must exist");
const loader=html.slice(start,end);
const realtimeStart=html.indexOf("async function syncNotificationsRealtime()");
const realtimeEnd=html.indexOf("\n\nasync function loadNotifications()",realtimeStart);
const realtime=html.slice(realtimeStart,realtimeEnd);

assert.match(loader,/select\("id",\{count:"exact",head:true\}\)/);
assert.match(loader,/\.is\("read_at",null\)/);
assert.match(loader,/\.limit\(50\)/);
assert.match(loader,/countAvailable=!unreadResult\.error&&Number\.isFinite\(Number\(unreadResult\.count\)\)/);
assert.doesNotMatch(loader,/notificationRows\.filter\(n=>!n\.read_at\)/);
assert.match(realtime,/notificationRealtimeStatus/);
assert.match(realtime,/will check every 30 seconds while this screen is visible/);
assert.match(html,/Live updates work while TIMOVO is open\. Background push notifications are not enabled yet\./);
assert.match(migration,/notifications_unread_user_idx/);
assert.match(migration,/where read_at is null/i);
console.log("Passenger notification unread count, connection state and honest background-push messaging checks passed.");
