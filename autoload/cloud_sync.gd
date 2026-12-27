extends Node

signal auth_changed(logged_in: bool, display_name: String)
signal sync_status_changed(message: String, ok: bool)
signal leaderboard_loaded(entries: Array)

const CONFIG_PATH := "res://config/public_config.json"
const AUTH_CACHE_PATH := "user://eclipse_auth.json"
const REQUEST_TIMEOUT := 10.0

var supabase_url: String = ""
var publishable_key: String = ""

var access_token: String = ""
var refresh_token: String = ""
var user_id: String = ""
var user_email: String = ""
var display_name: String = "Soul Keeper"
var is_busy: bool = false
var last_sync_unix: int = 0


func _ready() -> void:
	_load_public_config()
	_load_cached_auth()


func _load_public_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	supabase_url = str(parsed.get("supabase_url", "")).strip_edges().trim_suffix("/")
	var key := str(parsed.get("supabase_publishable_key", "")).strip_edges()
	# Security guard: never allow secret / service_role keys inside client builds.
	if _is_forbidden_secret_key(key):
		push_error("CloudSync BLOCKED: Never put a Supabase secret/service_role key in the game client!")
		publishable_key = ""
		return
	publishable_key = key


static func _is_forbidden_secret_key(key: String) -> bool:
	var lower := key.to_lower()
	return lower.begins_with("sb_secret_") or lower.contains("service_role")


func is_configured() -> bool:
	return not supabase_url.is_empty() and not publishable_key.is_empty() and not _is_forbidden_secret_key(publishable_key)


func is_logged_in() -> bool:
	return is_configured() and not access_token.is_empty() and not user_id.is_empty()


func _load_cached_auth() -> void:
	if not FileAccess.file_exists(AUTH_CACHE_PATH):
		return
	var file := FileAccess.open(AUTH_CACHE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	access_token = str(parsed.get("access_token", ""))
	refresh_token = str(parsed.get("refresh_token", ""))
	user_id = str(parsed.get("user_id", ""))
	user_email = str(parsed.get("user_email", ""))
	display_name = str(parsed.get("display_name", "Soul Keeper"))


func _save_cached_auth() -> void:
	var file := FileAccess.open(AUTH_CACHE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"access_token": access_token,
		"refresh_token": refresh_token,
		"user_id": user_id,
		"user_email": user_email,
		"display_name": display_name,
	}, "\t"))
	file.close()


func sign_out() -> void:
	access_token = ""
	refresh_token = ""
	user_id = ""
	user_email = ""
	if FileAccess.file_exists(AUTH_CACHE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTH_CACHE_PATH))
	auth_changed.emit(false, display_name)
	sync_status_changed.emit("Da dang xuat Cloud (choi Offline).", true)


func _base_headers(use_auth: bool = true) -> PackedStringArray:
	var headers := PackedStringArray([
		"apikey: " + publishable_key,
		"Content-Type: application/json",
	])
	if use_auth and not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	else:
		headers.append("Authorization: Bearer " + publishable_key)
	return headers


func _request_json(method: HTTPClient.Method, endpoint: String, body: Variant = null,
		use_auth: bool = true, extra_headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	if not is_configured():
		return {"ok": false, "code": 0, "error": "Chua cau hinh Supabase URL / Publishable Key trong config/public_config.json"}
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)

	var headers := _base_headers(use_auth)
	for h in extra_headers:
		headers.append(h)

	var payload := "" if body == null else JSON.stringify(body)
	var url := supabase_url + endpoint
	var err := http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "error": "Khong the ket noi mang (ma %d)" % err}

	var response: Array = await http.request_completed
	http.queue_free()
	var result_code: int = response[0]
	var status_code: int = response[1]
	var raw_body: PackedByteArray = response[3]
	if result_code != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "code": 0, "error": "Mat mang hoac het thoi gian ket noi"}

	var text := raw_body.get_string_from_utf8()
	var parsed = JSON.parse_string(text) if not text.is_empty() else {}
	var ok := status_code >= 200 and status_code < 300
	var err_msg := ""
	if not ok:
		if parsed is Dictionary:
			err_msg = str(parsed.get("msg", parsed.get("error_description", parsed.get("message", "Loi HTTP %d" % status_code))))
		else:
			err_msg = "Loi HTTP %d" % status_code
	return {"ok": ok, "code": status_code, "data": parsed, "error": err_msg}


func sign_up_email(email: String, password: String, p_display_name: String) -> Dictionary:
	var clean_name := p_display_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Soul Keeper"
	var res := await _request_json(HTTPClient.METHOD_POST, "/auth/v1/signup", {
		"email": email.strip_edges(),
		"password": password,
		"data": {"display_name": clean_name.left(24)},
	}, false)
	return _apply_auth_response(res, clean_name, "Dang ky thanh cong!")


func sign_in_email(email: String, password: String) -> Dictionary:
	var res := await _request_json(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password", {
		"email": email.strip_edges(),
		"password": password,
	}, false)
	return _apply_auth_response(res, display_name, "Dang nhap thanh cong!")


func sign_in_anonymous(p_display_name: String) -> Dictionary:
	var clean_name := p_display_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Soul Keeper"
	var res := await _request_json(HTTPClient.METHOD_POST, "/auth/v1/signup", {
		"data": {"display_name": clean_name.left(24)},
	}, false)
	return _apply_auth_response(res, clean_name, "Da dang nhap khach Cloud!")


func _apply_auth_response(res: Dictionary, fallback_name: String, ok_msg: String) -> Dictionary:
	if not res.ok:
		sync_status_changed.emit(res.error, false)
		return res
	var data: Dictionary = res.data if res.data is Dictionary else {}
	var session: Dictionary = data.get("session", data) if data.get("session") is Dictionary else data
	var user: Dictionary = data.get("user", session.get("user", {}))
	access_token = str(session.get("access_token", ""))
	refresh_token = str(session.get("refresh_token", ""))
	user_id = str(user.get("id", ""))
	user_email = str(user.get("email", ""))
	var meta: Dictionary = user.get("user_metadata", {}) if user.get("user_metadata") is Dictionary else {}
	display_name = str(meta.get("display_name", fallback_name)).left(24)
	if display_name.is_empty():
		display_name = "Soul Keeper"
	if access_token.is_empty():
		sync_status_changed.emit("Da tao tai khoan. Kiem tra email xac nhan neu duoc bat.", true)
		return {"ok": true, "needs_confirmation": true}
	_save_cached_auth()
	GameManager.player_name = display_name
	auth_changed.emit(true, display_name)
	sync_status_changed.emit(ok_msg, true)
	return {"ok": true, "user_id": user_id, "display_name": display_name}


func refresh_session() -> bool:
	if refresh_token.is_empty() or not is_configured():
		return false
	var res := await _request_json(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {
		"refresh_token": refresh_token,
	}, false)
	if not res.ok:
		return false
	var out := _apply_auth_response(res, display_name, "Da lam moi phien Cloud.")
	return bool(out.get("ok", false))


func push_save(save_dict: Dictionary, team_power: int, highest_stage: int, client_ts: int) -> Dictionary:
	if not is_logged_in():
		return {"ok": false, "error": "Chua dang nhap Cloud"}
	is_busy = true
	var upsert_headers := PackedStringArray(["Prefer: resolution=merge-duplicates,return=minimal"])
	var save_payload := {
		"user_id": user_id,
		"save_version": 1,
		"save_json": save_dict,
		"highest_stage_cleared": clampi(highest_stage, 0, 7),
		"team_power": clampi(team_power, 0, 500000),
		"client_updated_at": client_ts,
	}
	var save_res := await _request_json(HTTPClient.METHOD_POST, "/rest/v1/player_saves?on_conflict=user_id",
		save_payload, true, upsert_headers)
	if not save_res.ok and save_res.code == 401 and await refresh_session():
		save_res = await _request_json(HTTPClient.METHOD_POST, "/rest/v1/player_saves?on_conflict=user_id",
			save_payload, true, upsert_headers)
	if not save_res.ok:
		is_busy = false
		sync_status_changed.emit("Loi dong bo save: " + save_res.error, false)
		return save_res

	var lb_payload := {
		"user_id": user_id,
		"display_name": display_name.left(24),
		"highest_stage_cleared": clampi(highest_stage, 0, 7),
		"team_power": clampi(team_power, 0, 500000),
	}
	var lb_res := await _request_json(HTTPClient.METHOD_POST, "/rest/v1/leaderboard?on_conflict=user_id",
		lb_payload, true, upsert_headers)
	is_busy = false
	if not lb_res.ok:
		sync_status_changed.emit("Da luu tien trinh, loi cap nhat BXH: " + lb_res.error, false)
		return lb_res

	last_sync_unix = int(Time.get_unix_time_from_system())
	sync_status_changed.emit("Da dong bo Cloud & BXH thanh cong!", true)
	return {"ok": true}


func pull_save() -> Dictionary:
	if not is_logged_in():
		return {"ok": false, "error": "Chua dang nhap Cloud"}
	is_busy = true
	var res := await _request_json(
		HTTPClient.METHOD_GET,
		"/rest/v1/player_saves?user_id=eq.%s&select=save_json,client_updated_at,highest_stage_cleared,team_power&limit=1" % user_id.uri_encode(),
		null, true
	)
	if not res.ok and res.code == 401 and await refresh_session():
		res = await _request_json(
			HTTPClient.METHOD_GET,
			"/rest/v1/player_saves?user_id=eq.%s&select=save_json,client_updated_at,highest_stage_cleared,team_power&limit=1" % user_id.uri_encode(),
			null, true
		)
	is_busy = false
	if not res.ok:
		sync_status_changed.emit("Loi tai save Cloud: " + res.error, false)
		return res
	if res.data is Array and not res.data.is_empty() and res.data[0] is Dictionary:
		return {"ok": true, "record": res.data[0]}
	return {"ok": true, "record": {}}


func fetch_leaderboard(limit: int = 20) -> Dictionary:
	if not is_configured():
		var err := {"ok": false, "entries": [], "error": "Chua cau hinh Supabase trong config/public_config.json"}
		leaderboard_loaded.emit([])
		return err
	var res := await _request_json(
		HTTPClient.METHOD_GET,
		"/rest/v1/leaderboard?select=display_name,highest_stage_cleared,team_power,updated_at&order=highest_stage_cleared.desc,team_power.desc,updated_at.asc&limit=%d" % clampi(limit, 1, 50),
		null, false
	)
	var rows: Array = res.data if res.ok and res.data is Array else []
	leaderboard_loaded.emit(rows)
	if not res.ok:
		sync_status_changed.emit("Khong tai duoc BXH: " + res.error, false)
		return {"ok": false, "entries": [], "error": res.error}
	return {"ok": true, "entries": rows}
