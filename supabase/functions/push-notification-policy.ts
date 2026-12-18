export type PushEventType =
  | "trip_update"
  | "booking_update"
  | "safety_update"
  | "account_update";

export type SafePushPayload = {
  type: PushEventType | "generic";
  title: string;
  body: string;
  url: "./";
};

const SAFE_MESSAGES: Record<PushEventType, { title: string; body: string }> = {
  trip_update: {
    title: "TIMOVO trip update",
    body: "There is an update to your trip. Open TIMOVO to view it.",
  },
  booking_update: {
    title: "TIMOVO booking update",
    body: "Your booking has an update. Open TIMOVO to view it.",
  },
  safety_update: {
    title: "TIMOVO safety update",
    body: "There is an important safety update. Open TIMOVO to view it.",
  },
  account_update: {
    title: "TIMOVO account update",
    body: "There is an update to your account. Open TIMOVO to view it.",
  },
};

export function createSafePushPayload(eventType: unknown): SafePushPayload {
  if (
    typeof eventType === "string" &&
    Object.prototype.hasOwnProperty.call(SAFE_MESSAGES, eventType)
  ) {
    const type = eventType as PushEventType;
    return { type, ...SAFE_MESSAGES[type], url: "./" };
  }

  return {
    type: "generic",
    title: "TIMOVO update",
    body: "You have a new update. Open TIMOVO to view it.",
    url: "./",
  };
}
