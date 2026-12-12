import { onRequest } from "./chat.js";

function assertEquals(actual: unknown, expected: unknown) { if (JSON.stringify(actual) !== JSON.stringify(expected)) throw new Error("Expected " + JSON.stringify(expected) + ", received " + JSON.stringify(actual)); }
function assertStringIncludes(actual: unknown, expected: string) { if (typeof actual !== "string" || !actual.includes(expected)) throw new Error("Expected text to include " + expected); }

const booking = {
  pickup: "FUTA South Gate",
  destination: "Akure Central",
  service: "ride",
  vehicle: "Economy car",
  scheduled: false,
  date_phrase: null,
  clarification: ""
};

function request(body: unknown, { host = "timovo.pages.dev", origin = "https://timovo.pages.dev", ip = "198.51.100.10" }: { host?: string; origin?: string | null; ip?: string } = {}) {
  return new Request(`https://${host}/api/ai/chat`, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      ...(origin ? { Origin: origin } : {}),
      "CF-Connecting-IP": ip
    },
    body: typeof body === "string" ? body : JSON.stringify(body)
  });
}

function environment(responseText: string) {
  let captured: { model: string; input: { messages: Array<{ role: string; content: string }>; [key: string]: unknown } } | undefined;
  return {
    env: {
      AI: {
        run: async (model: string, input: { messages: Array<{ role: string; content: string }>; [key: string]: unknown }) => {
          captured = { model, input };
          return { response: responseText };
        }
      }
    },
    captured: () => captured
  };
}

Deno.test("booking mode returns only the approved, normalized journey fields", async () => {
  const mock = environment(JSON.stringify({ ...booking, unexpected: "must not escape" }));
  const response = await onRequest({
    request: request({ mode: "booking", prompt: "Take me from FUTA South Gate to Akure Central" }),
    env: mock.env
  });
  assertEquals(response.status, 200);
  const body = await response.json() as Record<string, any>;
  assertEquals(body.ok, true);
  assertEquals(body.mode, "booking");
  assertEquals(body.booking, booking);
  assertStringIncludes(mock.captured()?.input.messages[0]?.content ?? "", "Never invent");
});

Deno.test("booking mode rejects unsupported service and vehicle values", async () => {
  const mock = environment(JSON.stringify({
    pickup: "A".repeat(150),
    destination: "Market",
    service: "bank_transfer",
    vehicle: "Aircraft",
    scheduled: "true",
    date_phrase: "Tomorrow",
    clarification: 42
  }));
  const response = await onRequest({
    request: request({ mode: "booking", prompt: "Take me to the market" }, { ip: "198.51.100.11" }),
    env: mock.env
  });
  const body = await response.json() as Record<string, any>;
  assertEquals(response.status, 200);
  assertEquals(body.booking.pickup.length, 120);
  assertEquals(body.booking.destination, "Market");
  assertEquals(body.booking.service, null);
  assertEquals(body.booking.vehicle, null);
  assertEquals(body.booking.scheduled, false);
  assertEquals(body.booking.date_phrase, "Tomorrow");
  assertEquals(body.booking.clarification, "");
  assertEquals(Object.keys(body.booking).sort(), ["clarification", "date_phrase", "destination", "pickup", "scheduled", "service", "vehicle"]);
});

Deno.test("malformed model JSON fails closed without creating a booking", async () => {
  const mock = environment("I think the user wants a ride.");
  const response = await onRequest({
    request: request({ mode: "booking", prompt: "Take me somewhere" }, { ip: "198.51.100.12" }),
    env: mock.env
  });
  assertEquals(response.status, 422);
  assertEquals((await response.json()).ok, undefined);
});

Deno.test("preview host is denied before invoking the AI binding", async () => {
  let called = false;
  const response = await onRequest({
    request: request({ mode: "booking", prompt: "FUTA to Akure" }, {
      host: "feature-live-driver-discover.timovo.pages.dev",
      origin: "https://feature-live-driver-discover.timovo.pages.dev",
      ip: "198.51.100.13"
    }),
    env: { AI: { run: async () => { called = true; return { response: "{}" }; } } }
  });
  assertEquals(response.status, 403);
  assertEquals(called, false);
});

Deno.test("untrusted browser origins are rejected", async () => {
  const mock = environment(JSON.stringify(booking));
  const response = await onRequest({
    request: request({ mode: "booking", prompt: "FUTA to Akure" }, {
      origin: "https://attacker.example",
      ip: "198.51.100.14"
    }),
    env: mock.env
  });
  assertEquals(response.status, 403);
});

Deno.test("oversized request bodies are rejected before parsing or model invocation", async () => {
  let called = false;
  const response = await onRequest({
    request: request("x".repeat(6001), { ip: "198.51.100.15" }),
    env: { AI: { run: async () => { called = true; return { response: "{}" }; } } }
  });
  assertEquals(response.status, 413);
  assertEquals(called, false);
});

Deno.test("public booking interpretation is rate-limited", async () => {
  const mock = environment(JSON.stringify(booking));
  let last;
  for (let i = 0; i < 5; i++) {
    last = await onRequest({
      request: request({ mode: "booking", prompt: "FUTA to Akure" }, { ip: "198.51.100.16" }),
      env: mock.env
    });
  }
  assertEquals(last?.status, 429);
});
