import { createSafePushPayload } from "./push-notification-policy.ts";

Deno.test("known event types map to fixed generic copy", () => {
  const payload = createSafePushPayload("trip_update");
  if (payload.type !== "trip_update") throw new Error("Expected trip update type");
  if (payload.title !== "TIMOVO trip update") throw new Error("Unexpected title");
  if (payload.body !== "There is an update to your trip. Open TIMOVO to view it.") {
    throw new Error("Unexpected body");
  }
  if (payload.url !== "./") throw new Error("Notification must use local navigation");
});

Deno.test("unknown event types use a generic safe fallback", () => {
  const payload = createSafePushPayload("admin_override");
  if (payload.type !== "generic") throw new Error("Expected generic fallback");
  if (payload.title !== "TIMOVO update") throw new Error("Unexpected fallback title");
  if (payload.url !== "./") throw new Error("Fallback must use local navigation");
});

Deno.test("untrusted customer details are never copied into push payload", () => {
  const attackerControlled = {
    type: "trip_update",
    title: "Passenger name: Ada",
    body: "Pickup: 12 Example Street; phone: 08000000000",
    url: "https://attacker.example",
  };
  const payload = createSafePushPayload(attackerControlled.type);
  const serialized = JSON.stringify(payload);
  for (const secret of ["Ada", "Example Street", "08000000000", "attacker.example"]) {
    if (serialized.includes(secret)) throw new Error("Untrusted/private content leaked into payload");
  }
  if (payload.url !== "./") throw new Error("External navigation must be rejected");
});

Deno.test("null and non-string event types safely fall back", () => {
  for (const eventType of [null, undefined, 42, {}, []]) {
    if (createSafePushPayload(eventType).type !== "generic") {
      throw new Error("Invalid event type did not use generic fallback");
    }
  }
});
