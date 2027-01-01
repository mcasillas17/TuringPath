import { createRemoteJWKSet, importPKCS8, jwtVerify, SignJWT } from "npm:jose@6.3.1";

const apple = "https://appleid.apple.com";
const keys = createRemoteJWKSet(new URL(apple + "/auth/keys"));

async function appleRequest(endpoint: "token" | "revoke", fields: Record<string, string>) {
  const team = Deno.env.get("APPLE_TEAM_ID");
  const keyId = Deno.env.get("APPLE_KEY_ID");
  const client = Deno.env.get("APPLE_CLIENT_ID");
  const pem = Deno.env.get("APPLE_PRIVATE_KEY");
  if (!team || !keyId || !client || !pem) throw new Error("Missing Apple configuration");
  const secret = await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: keyId })
    .setIssuer(team).setSubject(client).setAudience(apple)
    .setIssuedAt().setExpirationTime("5m")
    .sign(await importPKCS8(pem.replaceAll("\\n", "\n"), "ES256"));
  const response = await fetch(apple + "/auth/" + endpoint, {
    method: "POST",
    redirect: "error",
    signal: AbortSignal.timeout(7500),
    body: new URLSearchParams({ ...fields, client_id: client, client_secret: secret }),
  });
  if (response.status !== 200) throw new Error("Apple request unsuccessful");
  return { response, client };
}

export async function exchangeCode(code: string, subject: string): Promise<string> {
  const { response, client } = await appleRequest("token", { code, grant_type: "authorization_code" });
  const result = await response.json();
  if (typeof result.refresh_token !== "string" || !result.refresh_token) {
    throw new Error("Missing Apple refresh token");
  }
  // Bind the code to the verified Supabase Apple identity, even if a caller
  // submits a valid authorization code belonging to a different Apple ID.
  await jwtVerify(result.id_token, keys, {
    algorithms: ["RS256"],
    issuer: apple,
    audience: client,
    subject,
    requiredClaims: ["sub", "exp", "iat"],
  });
  return result.refresh_token;
}

export async function revokeToken(token: string): Promise<void> {
  await appleRequest("revoke", { token, token_type_hint: "refresh_token" });
}
