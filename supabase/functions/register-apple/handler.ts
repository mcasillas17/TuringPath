import { accountRequest, json } from "../_shared/account.ts";
import { exchangeCode } from "../_shared/apple.ts";

export function registerApple(req: Request): Promise<Response> {
  return accountRequest(req, async (admin, user) => {
    const identity = user.identities?.find((i) => i.provider === "apple");
    const subject = identity?.identity_data?.sub ?? identity?.id;
    if (typeof subject !== "string" || !subject) return json({ error: "No linked Apple ID" }, 403);
    const body = await req.json().catch(() => null);
    if (typeof body?.code !== "string" || !body.code || body.code.length > 4096) {
      return json({ error: "Missing authorization code" }, 400);
    }
    const token = await exchangeCode(body.code, subject);
    const { error } = await admin.rpc("store_apple_refresh_token", {
      account_id: user.id,
      apple_token: token,
    });
    if (error) return json({ error: "Could not register Apple ID" }, 503);
    return json({ ok: true, registered: true });
  });
}
