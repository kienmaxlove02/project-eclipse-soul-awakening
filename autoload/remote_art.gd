extends Node

## Lazy Cloudinary image loader for large non-startup artwork only.
## Fetches transformed WebP assets (`f_webp,q_auto`), caches them to `user://remote_cache/`,
## and gracefully falls back to local textures/UI when offline or on error.

const CONFIG_PATH := "res://config/public_config.json"
const CACHE_DIR := "user://remote_cache"
const REQUEST_TIMEOUT := 8.0
const MAX_CACHE_BYTES := 20 * 1024 * 1024

var cloud_name: String = ""
var asset_map: Dictionary = {}
var _mem_cache: Dictionary[String, Texture2D] = {}
var _in_flight: Dictionary = {}


func _ready() -> void:
	_load_config()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))


func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	cloud_name = str(parsed.get("cloudinary_cloud_name", "")).strip_edges()
	var assets = parsed.get("cloudinary_assets", {})
	if assets is Dictionary:
		asset_map = assets


func is_configured() -> bool:
	return not cloud_name.is_empty()


func build_cloudinary_url(public_id: String, max_width: int = 1280) -> String:
	var clean_id := public_id.strip_edges().trim_prefix("/")
	if cloud_name.is_empty() or clean_id.is_empty():
		return ""
	var width_param := ",w_%d,c_limit" % clampi(max_width, 128, 1920)
	return "https://res.cloudinary.com/%s/image/upload/f_webp,q_auto%s/%s" % [
		cloud_name.uri_encode(), width_param, clean_id
	]


func get_cache_path(asset_key: String, max_width: int = 1280) -> String:
	var safe_key := asset_key.replace("/", "_").replace("\\", "_").replace(":", "_")
	return "%s/%s_w%d.webp" % [CACHE_DIR, safe_key, max_width]


func load_remote_texture(asset_key: String, max_width: int = 1280,
		fallback: Texture2D = null) -> Texture2D:
	var cache_id := "%s_w%d" % [asset_key, max_width]
	if _mem_cache.has(cache_id):
		return _mem_cache[cache_id]

	# 1. Try local disk cache in user://remote_cache/ first (works 100% offline).
	var disk_path := get_cache_path(asset_key, max_width)
	var cached_tex := _load_webp_from_disk(disk_path)
	if cached_tex != null:
		_mem_cache[cache_id] = cached_tex
		return cached_tex

	# 2. If Cloudinary isn't configured or key not mapped, use fallback immediately.
	if not is_configured() or not asset_map.has(asset_key):
		return fallback

	var url := build_cloudinary_url(str(asset_map[asset_key]), max_width)
	if url.is_empty():
		return fallback

	# 3. Download WebP asynchronously via HTTPRequest.
	if _in_flight.has(cache_id):
		return fallback
	_in_flight[cache_id] = true

	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)
	var err := http.request(url)
	if err != OK:
		http.queue_free()
		_in_flight.erase(cache_id)
		return fallback

	var response: Array = await http.request_completed
	http.queue_free()
	_in_flight.erase(cache_id)

	var result_code: int = response[0]
	var status_code: int = response[1]
	var body: PackedByteArray = response[3]
	if result_code != HTTPRequest.RESULT_SUCCESS or status_code != 200 or body.is_empty():
		return fallback

	var tex := _decode_webp_bytes(body)
	if tex == null:
		return fallback

	_save_webp_to_disk(disk_path, body)
	_mem_cache[cache_id] = tex
	return tex


func apply_to_texture_rect(asset_key: String, rect: TextureRect, max_width: int = 1280,
		fallback: Texture2D = null, show_on_success: bool = true) -> void:
	if rect == null:
		return
	var tex := await load_remote_texture(asset_key, max_width, fallback)
	if not is_instance_valid(rect):
		return
	if tex != null:
		rect.texture = tex
		if show_on_success:
			rect.visible = true
	elif fallback != null:
		rect.texture = fallback


func clear_cache() -> void:
	_mem_cache.clear()
	var dir := DirAccess.open(CACHE_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir():
			dir.remove(fname)
		fname = dir.get_next()
	dir.list_dir_end()


func _decode_webp_bytes(bytes: PackedByteArray) -> Texture2D:
	var img := Image.new()
	if img.load_webp_from_buffer(bytes) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _load_webp_from_disk(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	return _decode_webp_bytes(bytes)


func _save_webp_to_disk(path: String, bytes: PackedByteArray) -> void:
	if bytes.size() > MAX_CACHE_BYTES:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_buffer(bytes)
	file.close()
