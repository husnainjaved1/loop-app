// Loop — LiveKit token Edge Function (Week 5 LIVE)
//
// App yahan se LiveKit join token leti hai. LiveKit API secret sirf
// is function ke env (secrets) mein rehta hai, app/code mein kabhi nahi.
//
// Request:  POST { room: "<live_rooms.id>", role: "host" | "viewer" }
//           Authorization: Bearer <Supabase session JWT>
// Response: { token: "<LiveKit JWT>" }
//
// Deploy (owner ke steps, README mein bhi hain):
//   supabase functions deploy livekit-token
//   supabase secrets set LIVEKIT_API_KEY=... LIVEKIT_API_SECRET=...
// (SUPABASE_URL / SUPABASE_ANON_KEY Edge Functions mein auto milte hain.)

import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary)
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

/// LiveKit access token = HS256 JWT, API secret se sign hota hai.
/// (livekit-server-sdk ki jagah khud sign karna zyada reliable hai:
/// koi extra dependency nahi, format LiveKit docs ke mutabiq hai.)
async function signLiveKitToken(opts: {
  apiKey: string;
  apiSecret: string;
  identity: string;
  name?: string;
  room: string;
  canPublish: boolean;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "HS256", typ: "JWT" };
  const payload = {
    iss: opts.apiKey,
    sub: opts.identity,
    name: opts.name ?? opts.identity,
    nbf: now - 10,
    exp: now + 60 * 60 * 2, // 2 ghante (live max 30 min hai app mein)
    video: {
      room: opts.room,
      roomJoin: true,
      canPublish: opts.canPublish,
      canSubscribe: true,
      canPublishData: true,
    },
  };
  const encoder = new TextEncoder();
  const unsigned = `${base64Url(encoder.encode(JSON.stringify(header)))}.${
    base64Url(encoder.encode(JSON.stringify(payload)))
  }`;
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(opts.apiSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    encoder.encode(unsigned),
  );
  return `${unsigned}.${base64Url(new Uint8Array(signature))}`;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ error: "Sirf POST allowed hai" }, 405);
  }

  const apiKey = Deno.env.get("LIVEKIT_API_KEY");
  const apiSecret = Deno.env.get("LIVEKIT_API_SECRET");
  if (!apiKey || !apiSecret) {
    return json(
      { error: "LiveKit secrets set nahi hain (server config)" },
      500,
    );
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return json({ error: "Login zaroori hai" }, 401);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: authHeader } } },
  );

  const { data: userData, error: userError } = await supabase.auth
    .getUser();
  const user = userData?.user;
  if (userError || !user) {
    return json({ error: "Session durust nahi, dobara login karo" }, 401);
  }

  let body: { room?: unknown; role?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "Body JSON hona chahiye" }, 400);
  }
  const room = typeof body.room === "string" ? body.room.trim() : "";
  const role = body.role === "host" ? "host" : "viewer";
  if (!room) {
    return json({ error: "room zaroori hai" }, 400);
  }

  // Room asal live_rooms row honi chahiye aur live honi chahiye.
  // Host token sirf usi ko milega jis ki room hai.
  const { data: liveRoom, error: roomError } = await supabase
    .from("live_rooms")
    .select("id, host_id, status")
    .eq("id", room)
    .maybeSingle();
  if (roomError || !liveRoom || liveRoom.status !== "live") {
    return json({ error: "Ye live room nahi mili ya khatam ho gayi" }, 404);
  }
  if (role === "host" && liveRoom.host_id !== user.id) {
    return json({ error: "Host sirf room ka malik ban sakta hai" }, 403);
  }

  // Naam ke liye username (na mile to identity hi naam hai).
  let name: string | undefined;
  const { data: profile } = await supabase
    .from("profiles")
    .select("username, display_name")
    .eq("id", user.id)
    .maybeSingle();
  if (profile?.username) {
    name = `@${profile.username}`;
  } else if (profile?.display_name) {
    name = profile.display_name;
  }

  const token = await signLiveKitToken({
    apiKey,
    apiSecret,
    identity: user.id,
    name,
    room,
    canPublish: role === "host",
  });

  return json({ token });
});
