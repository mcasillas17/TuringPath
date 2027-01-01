extends Node

## Lightweight Supabase REST client over Godot's built-in HTTPRequest.
## Enforces 2026 Supabase API key rules: `sb_publishable_...` goes strictly on
## the `apikey` header and NEVER in `Authorization: Bearer`.

var supabase_url := ""
var publishable_key := ""
var request_timeout := 15.0

func configure(url: String, key: String) -> void:
	supabase_url = url.strip_edges().trim_suffix("/")
	publishable_key = key.strip_edges()

func is_configured() -> bool:
	return supabase_url.begins_with("https://") and not publishable_key.is_empty()

static func build_headers(api_key: String, user_jwt: String = "", extra: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var headers := PackedStringArray([
		"apikey: " + api_key,
		"Content-Type: application/json",
		"Accept: application/json",
	])
	if not user_jwt.is_empty():
		headers.append("Authorization: Bearer " + user_jwt)
	for entry: String in extra:
		headers.append(entry)
	return headers

static func _base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=")

static func generate_pkce_pair() -> Dictionary:
	var crypto := Crypto.new()
	var verifier := _base64url(crypto.generate_random_bytes(32))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(verifier.to_utf8_buffer())
	var challenge := _base64url(ctx.finish())
	return {"verifier": verifier, "challenge": challenge}

static func generate_nonce_pair() -> Dictionary:
	var crypto := Crypto.new()
	var raw := _base64url(crypto.generate_random_bytes(24))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw.to_utf8_buffer())
	var hashed := ctx.finish().hex_encode()
	return {"raw": raw, "hashed": hashed}

func build_pkce_authorize_url(provider: String, redirect_to: String, code_challenge: String) -> String:
	if not is_configured():
		return ""
	return "%s/auth/v1/authorize?provider=%s&redirect_to=%s&code_challenge=%s&code_challenge_method=S256" % [
		supabase_url,
		provider.uri_encode(),
		redirect_to.uri_encode(),
		code_challenge.uri_encode(),
	]

func sign_in_with_id_token(
	provider: String,
	id_token: String,
	nonce: String = "",
	provider_access_token: String = "",
	link_to_jwt: String = ""
) -> Dictionary:
	var payload := {
		"provider": provider,
		"id_token": id_token,
	}
	if not nonce.is_empty():
		payload["nonce"] = nonce
	if not provider_access_token.is_empty():
		payload["access_token"] = provider_access_token
	if not link_to_jwt.is_empty():
		payload["link_identity"] = true
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/auth/v1/token?grant_type=id_token",
		payload,
		link_to_jwt
	)

func exchange_pkce_code(auth_code: String, code_verifier: String) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/auth/v1/token?grant_type=pkce",
		{"auth_code": auth_code, "code_verifier": code_verifier}
	)

func refresh_session(refresh_token: String) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/auth/v1/token?grant_type=refresh_token",
		{"refresh_token": refresh_token}
	)

func sign_out(user_jwt: String) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/auth/v1/logout", {}, user_jwt)

func sync_player_state(user_jwt: String, snapshot: Dictionary) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/rest/v1/rpc/sync_player_state",
		{"payload": snapshot},
		user_jwt
	)

func invoke_function(function_name: String, user_jwt: String, body: Dictionary = {}) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/functions/v1/" + function_name,
		body,
		user_jwt
	)

func _request_json(method: HTTPClient.Method, path: String, body: Dictionary = {}, user_jwt: String = "") -> Dictionary:
	if not is_configured():
		return {"ok": false, "status": 0, "error": "Cloud sync is not configured for this build."}
	if not is_inside_tree():
		return {"ok": false, "status": 0, "error": "Supabase client is not mounted."}
	var req := HTTPRequest.new()
	req.timeout = request_timeout
	add_child(req)
	var headers := build_headers(publishable_key, user_jwt)
	var raw_body := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := req.request(supabase_url + path, headers, method, raw_body)
	if err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "error": "Network error: " + error_string(err)}
	var response: Array = await req.request_completed
	req.queue_free()
	var transport_result: int = response[0]
	var status: int = response[1]
	var raw_bytes: PackedByteArray = response[3]
	if transport_result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": status, "error": "Could not reach Turing Path cloud."}
	var text := raw_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else {}
	if status >= 200 and status < 300:
		return {"ok": true, "status": status, "data": parsed if parsed != null else {}}
	var message := "Request failed (%d)." % status
	if parsed is Dictionary:
		var parsed_dict: Dictionary = parsed
		var extracted := str(parsed_dict.get("msg", parsed_dict.get("error_description", parsed_dict.get("message", parsed_dict.get("error", "")))))
		if not extracted.is_empty():
			message = extracted
	return {"ok": false, "status": status, "error": message, "data": parsed}
