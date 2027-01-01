// Requires --allow-env only. Network access remains disabled.
import { deleteAccount } from "../functions/delete-account/handler.ts";
import { registerApple } from "../functions/register-apple/handler.ts";
import { exportJWK, exportPKCS8, generateKeyPair, SignJWT } from "npm:jose@6.3.1";

Deno.test("Bind Apple grants to verified subjects and require revocation before deletion", async () => {
  const { privateKey } = await generateKeyPair("ES256", { extractable: true });
  const fixture = {
    SUPABASE_URL: "https://test.invalid",
    TURING_SERVICE_KEY: "test-only",
    APPLE_TEAM_ID: "mock",
    APPLE_KEY_ID: "mock",
    APPLE_CLIENT_ID: "mock",
    APPLE_PRIVATE_KEY: await exportPKCS8(privateKey),
  };
  const saved = Object.entries(fixture).map(([key, value]) => {
    const old = Deno.env.get(key);
    Deno.env.set(key, value);
    return [key, old] as const;
  });
  const original = globalThis.fetch;
  try {
    const pair = await generateKeyPair("RS256");
    const key = { ...await exportJWK(pair.publicKey), kid: "test", alg: "RS256" };
    for (const subject of ["different", "linked"]) {
      let savedGrant = false;
      const jwt = await new SignJWT({}).setProtectedHeader({ alg: "RS256", kid: "test" })
        .setSubject(subject).setIssuedAt().setExpirationTime("1m")
        .setAudience("mock").setIssuer("https://appleid.apple.com").sign(pair.privateKey);
      globalThis.fetch = ((url: RequestInfo | URL, init?: RequestInit) => {
        const path = new URL(url instanceof Request ? url.url : url).pathname;
        if (path === "/auth/v1/user") {
          return Promise.resolve(
            Response.json({ id: "test-user", identities: [{ provider: "apple", id: "linked" }] }),
          );
        }
        if (path === "/auth/token") {
          return Promise.resolve(Response.json({ id_token: jwt, refresh_token: "test-grant" }));
        }
        if (path === "/auth/keys") return Promise.resolve(Response.json({ keys: [key] }));
        if (path.endsWith("/rpc/store_apple_refresh_token")) {
          const body = JSON.parse(String(init?.body));
          savedGrant = body.account_id === "test-user" && body.apple_token === "test-grant";
          return Promise.resolve(new Response(null, { status: 204 }));
        }
        throw new Error("Unexpected request");
      }) as typeof fetch;
      const result = await registerApple(
        new Request("https://test.invalid/register", {
          method: "POST",
          headers: { Authorization: "Bearer test-only" },
          body: JSON.stringify({ code: "single-use", user_id: "other" }),
        }),
      );
      if (savedGrant !== (subject === "linked") || result.ok !== savedGrant) {
        throw new Error("Apple grant mismatch " + subject + " " + result.status);
      }
    }
    for (const failure of ["lookup", "missing", "revoke", "none"]) {
      const calls: string[] = [];
      globalThis.fetch = ((url: RequestInfo | URL, init?: RequestInit) => {
        const path = new URL(url instanceof Request ? url.url : url).pathname;
        calls.push(path);
        if (path === "/auth/v1/user") {
          return Promise.resolve(
            Response.json({
              id: "10000000-0000-4000-a000-000000000001",
              app_metadata: { provider: "apple" },
            }),
          );
        }
        if (path.endsWith("/rpc/read_apple_refresh_token")) {
          if (!String(init?.body).includes('"account_id":"10000000-0000-4000-a000-000000000001"')) {
            throw new Error("Wrong account");
          }
          if (failure === "lookup") return Promise.resolve(Response.json({}, { status: 403 }));
          return Promise.resolve(Response.json(failure === "missing" ? null : "fake-token"));
        }
        if (path === "/auth/revoke") {
          return Promise.resolve(new Response(null, { status: failure === "revoke" ? 400 : 200 }));
        }
        if (path === "/auth/v1/admin/users/10000000-0000-4000-a000-000000000001") {
          return Promise.resolve(Response.json({ id: "10000000-0000-4000-a000-000000000001" }));
        }
        throw new Error("Unexpected request");
      }) as typeof fetch;
      const result = await deleteAccount(
        new Request("https://test.invalid/delete", {
          method: "POST",
          headers: { Authorization: "Bearer test-only" },
          body: JSON.stringify({ user_id: "second" }),
        }),
      );
      const deleted = calls.includes("/auth/v1/admin/users/10000000-0000-4000-a000-000000000001");
      if (
        deleted !== (failure === "none") || result.ok !== deleted ||
        (deleted && calls.indexOf("/auth/revoke") !== 2)
      ) {
        throw new Error(failure + " status " + result.status + " calls " + calls);
      }
    }
  } finally {
    globalThis.fetch = original;
    for (const [key, old] of saved) {
      if (old === undefined) Deno.env.delete(key);
      else Deno.env.set(key, old);
    }
  }
});
