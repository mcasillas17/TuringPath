import { createClient, type SupabaseClient, type User } from "npm:@supabase/supabase-js@2.121.0";

export function json(body: Record<string, unknown>, status = 200): Response {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store" } });
}

// The gateway accepts publishable API keys. Verify the user's JWT before
// using privileged credentials. Never use an account ID from the body.
export async function accountRequest(
  req: Request,
  handle: (admin: SupabaseClient, user: User) => Promise<Response>,
): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const token = req.headers.get("Authorization")?.match(/^Bearer (\S+)$/)?.[1];
  if (!token) return json({ error: "Missing session" }, 401);
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("TURING_SERVICE_KEY") ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return json({ error: "Missing configuration" }, 503);
  try {
    const admin = createClient(url, key, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data, error } = await admin.auth.getUser(token);
    if (error || !data.user) return json({ error: "Invalid session" }, 401);
    return await handle(admin, data.user);
  } catch {
    // Do not emit upstream payloads, token values or provider exceptions.
    return json({ error: "Account service unavailable" }, 503);
  }
}
