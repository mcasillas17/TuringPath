// Supabase Edge Function: delete-account
// Complies with Google Play Account Deletion policy and Apple App Store
// Review Guideline 5.1.1(v):
// 1. Verifies caller's Supabase Auth JWT.
// 2. Revokes stored Sign in with Apple refresh token via Apple's REST API
//    (`https://appleid.apple.com/auth/revoke`) when present.
// 3. Hard-deletes the user (`auth.admin.deleteUser(uid, false)`), cascading
//    `ON DELETE CASCADE` across all `public.*`, `private.*`, and `auth.sessions`.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const JSON_HEADERS = { "Content-Type": "application/json" };

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: JSON_HEADERS });
}

function base64UrlEncode(input: Uint8Array): string {
  let binary = "";
  for (const b of input) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function pemToPkcs8Bytes(pem: string): Uint8Array {
  const cleaned = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const bin = atob(cleaned);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

async function createAppleClientSecret(
  teamId: string,
  keyId: string,
  clientId: string,
  privateKeyPem: string,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(
    new TextEncoder().encode(JSON.stringify({ alg: "ES256", kid: keyId })),
  );
  const payload = base64UrlEncode(
    new TextEncoder().encode(
      JSON.stringify({
        iss: teamId,
        iat: now,
        exp: now + 300,
        aud: "https://appleid.apple.com",
        sub: clientId,
      }),
    ),
  );
  const signingInput = `${header}.${payload}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToPkcs8Bytes(privateKeyPem),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      { name: "ECDSA", hash: "SHA-256" },
      key,
      new TextEncoder().encode(signingInput),
    ),
  );
  return `${signingInput}.${base64UrlEncode(signature)}`;
}

async function maybeRevokeAppleToken(refreshToken: string): Promise<void> {
  const teamId = Deno.env.get("APPLE_TEAM_ID") ?? "";
  const keyId = Deno.env.get("APPLE_KEY_ID") ?? "";
  const clientId = Deno.env.get("APPLE_CLIENT_ID") ?? "";
  const privateKey = Deno.env.get("APPLE_PRIVATE_KEY") ?? "";
  if (!refreshToken || !teamId || !keyId || !clientId || !privateKey) {
    return;
  }
  const clientSecret = await createAppleClientSecret(teamId, keyId, clientId, privateKey);
  const params = new URLSearchParams({
    client_id: clientId,
    client_secret: clientSecret,
    token: refreshToken,
    token_type_hint: "refresh_token",
  });
  await fetch("https://appleid.apple.com/auth/revoke", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: params.toString(),
  });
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

  if (!supabaseUrl || !secretKey) {
    return jsonResponse({ error: "Server configuration incomplete" }, 500);
  }

  const admin = createClient(supabaseUrl, secretKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: userData, error: userError } = await admin.auth.getUser(userJwt);
  if (userError || !userData?.user) {
    return jsonResponse({ error: "Invalid user session" }, 401);
  }

  const userId = userData.user.id;

  // Revoke Sign in with Apple refresh token when one was stored for this user.
  const { data: appleRow } = await admin
    .schema("private")
    .from("apple_refresh_tokens")
    .select("refresh_token")
    .eq("user_id", userId)
    .maybeSingle();

  if (appleRow?.refresh_token) {
    try {
      await maybeRevokeAppleToken(appleRow.refresh_token);
    } catch (err) {
      console.error("Apple token revocation warning:", err);
    }
  }

  // Hard delete: cascades across user_profiles, completed_layouts, daily_records,
  // place_memories, place_discoveries, device_stats, apple_refresh_tokens, and sessions.
  const { error: deleteError } = await admin.auth.admin.deleteUser(userId, false);
  if (deleteError) {
    return jsonResponse({ error: "Failed to delete account" }, 500);
  }

  return jsonResponse({ ok: true, deleted: true });
});
