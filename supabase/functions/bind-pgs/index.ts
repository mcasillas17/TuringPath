// Supabase Edge Function: bind-pgs
// Exchanges a single-use Google Play Games Services v2 server auth code
// (`requestServerSideAccess`) for an OAuth access token, retrieves the
// verified Player ID via Play Games Services REST API, and stores it on
// `public.user_profiles.pgs_player_id` (Play Games Quality Checklist 1.4).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const JSON_HEADERS = { "Content-Type": "application/json" };

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: JSON_HEADERS });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return jsonResponse({ error: "Missing user bearer token" }, 401);
  }
  const userJwt = authHeader.slice(7).trim();

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const secretKey =
    Deno.env.get("SUPABASE_SECRET_KEY") ??
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    "";
  const webClientId = Deno.env.get("GOOGLE_WEB_CLIENT_ID") ?? "";
  const webClientSecret = Deno.env.get("GOOGLE_WEB_CLIENT_SECRET") ?? "";

  if (!supabaseUrl || !secretKey || !webClientId || !webClientSecret) {
    return jsonResponse({ error: "Server configuration incomplete" }, 500);
  }

  const admin = createClient(supabaseUrl, secretKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: userData, error: userError } = await admin.auth.getUser(userJwt);
  if (userError || !userData?.user) {
    return jsonResponse({ error: "Invalid user session" }, 401);
  }

  let body: { auth_code?: string };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const authCode = (body.auth_code ?? "").trim();
  if (!authCode) {
    return jsonResponse({ error: "Missing auth_code" }, 400);
  }

  // Exchange single-use server auth code with Google OAuth2 token endpoint.
  const tokenParams = new URLSearchParams({
    grant_type: "authorization_code",
    code: authCode,
    client_id: webClientId,
    client_secret: webClientSecret,
    redirect_uri: "",
  });

  const tokenResp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: tokenParams.toString(),
  });
  if (!tokenResp.ok) {
    return jsonResponse({ error: "Google token exchange failed" }, 401);
  }
  const tokenJson = (await tokenResp.json()) as { access_token?: string };
  if (!tokenJson.access_token) {
    return jsonResponse({ error: "Missing Google access token" }, 401);
  }

  // Retrieve verified Play Games Services Player ID directly from Google.
  const playerResp = await fetch("https://games.googleapis.com/games/v1/players/me", {
    headers: { Authorization: `Bearer ${tokenJson.access_token}` },
  });
  if (!playerResp.ok) {
    return jsonResponse({ error: "Play Games player verification failed" }, 401);
  }
  const playerJson = (await playerResp.json()) as { playerId?: string };
  const playerId = (playerJson.playerId ?? "").trim();
  if (!playerId) {
    return jsonResponse({ error: "Play Games playerId missing" }, 502);
  }

  const { error: upsertError } = await admin
    .from("user_profiles")
    .upsert(
      {
        user_id: userData.user.id,
        pgs_player_id: playerId,
        updated_at: new Date().toISOString(),
      },
      { onConflict: "user_id" },
    );

  if (upsertError) {
    return jsonResponse({ error: "Could not bind Play Games ID" }, 409);
  }

  return jsonResponse({ ok: true, pgs_bound: true });
});
