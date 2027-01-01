import { accountRequest, json } from "../_shared/account.ts";
import { revokeToken } from "../_shared/apple.ts";

export async function deleteAccount(req: Request): Promise<Response> {
  return await accountRequest(req, async (admin, user) => {
    const { data: token, error } = await admin.rpc("read_apple_refresh_token", {
      account_id: user.id,
    });
    if (error) return json({ error: "Could not check Apple authorization" }, 503);
    const hasApple = user.identities?.some((i) => i.provider === "apple") ||
      user.app_metadata.providers?.includes("apple") || user.app_metadata.provider === "apple";
    if (hasApple && !token) return json({ error: "Sign in with Apple again before deleting" }, 409);
    // Preserve the account and stored grant on any revocation failure so
    // deletion can be retried. Apple accepts previously revoked tokens.
    if (token) await revokeToken(token);
    const result = await admin.auth.admin.deleteUser(user.id, false);
    if (result.error) return json({ error: "Failed to delete account" }, 500);
    return json({ ok: true, deleted: true });
  });
}
