extends Node

## Manual GitHub Releases in-app update checker for Tidewood Android.
## Queries the latest GitHub Release over HTTPS, compares strict semver,
## and opens the direct APK download URL (or release page fallback) via OS.shell_open.

enum UpdateStatus {
	IDLE,
	CHECKING,
	UP_TO_DATE,
	UPDATE_AVAILABLE,
	OFFLINE,
	RATE_LIMITED,
	ERROR,
	NOT_CONFIGURED,
}

signal status_changed(new_status: UpdateStatus, message: String)
signal update_check_completed(has_update: bool, latest_version: String)

const REQUEST_TIMEOUT_SEC: float = 8.0
const USER_AGENT: String = "Tidewood-Android"

var status: UpdateStatus = UpdateStatus.IDLE
var status_message: String = "Tap Check for Updates to look for a new release."
var current_version: String = "0.1.0"
var latest_version: String = ""
var release_notes: String = ""
var release_html_url: String = ""
var apk_download_url: String = ""
var has_update_available: bool = false

var _http: HTTPRequest = null


func _ready() -> void:
	if Engine.has_singleton("GameConfig") or get_node_or_null("/root/GameConfig") != null:
		current_version = GameConfig.APP_VERSION
	_http = HTTPRequest.new()
	_http.name = "UpdateHTTPRequest"
	_http.timeout = REQUEST_TIMEOUT_SEC
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


func get_releases_api_url(owner: String = "", repo: String = "") -> String:
	var resolved_owner: String = owner if not owner.is_empty() else GameConfig.GITHUB_OWNER
	var resolved_repo: String = repo if not repo.is_empty() else GameConfig.GITHUB_REPO
	return "https://api.github.com/repos/%s/%s/releases/latest" % [resolved_owner, resolved_repo]


func get_download_url() -> String:
	if not apk_download_url.is_empty():
		return apk_download_url
	return release_html_url


func check_for_updates(owner_override: String = "", repo_override: String = "") -> void:
	if status == UpdateStatus.CHECKING:
		return

	var owner: String = owner_override.strip_edges() if not owner_override.is_empty() else GameConfig.GITHUB_OWNER.strip_edges()
	var repo: String = repo_override.strip_edges() if not repo_override.is_empty() else GameConfig.GITHUB_REPO.strip_edges()
	if owner.is_empty() or repo.is_empty() or owner.contains("<") or repo.contains("<"):
		has_update_available = false
		_set_status(UpdateStatus.NOT_CONFIGURED, "Update repository is not configured yet.")
		update_check_completed.emit(false, "")
		return

	_set_status(UpdateStatus.CHECKING, "Checking GitHub Releases...")
	var url: String = get_releases_api_url(owner, repo)
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: %s" % USER_AGENT,
		"Accept: application/vnd.github+json",
	])
	var err: Error = _http.request(url, headers)
	if err != OK:
		has_update_available = false
		_set_status(UpdateStatus.OFFLINE, "Could not start update request (offline or blocked).")
		update_check_completed.emit(false, "")


func open_download() -> Error:
	var url: String = get_download_url()
	if url.is_empty():
		return ERR_UNAVAILABLE
	return OS.shell_open(url)


func apply_release_response(result: int, response_code: int, body_text: String) -> bool:
	if result == HTTPRequest.RESULT_TIMEOUT:
		has_update_available = false
		_set_status(UpdateStatus.OFFLINE, "Update check timed out after 8 seconds.")
		update_check_completed.emit(false, "")
		return false

	if result == HTTPRequest.RESULT_CANT_CONNECT \
		or result == HTTPRequest.RESULT_CANT_RESOLVE \
		or result == HTTPRequest.RESULT_NO_RESPONSE \
		or result == HTTPRequest.RESULT_CONNECTION_ERROR:
		has_update_available = false
		_set_status(UpdateStatus.OFFLINE, "Offline — could not reach GitHub Releases.")
		update_check_completed.emit(false, "")
		return false

	if result != HTTPRequest.RESULT_SUCCESS:
		has_update_available = false
		_set_status(UpdateStatus.ERROR, "Network error while checking for updates (code %d)." % result)
		update_check_completed.emit(false, "")
		return false

	if response_code == 403 or response_code == 429:
		has_update_available = false
		_set_status(UpdateStatus.RATE_LIMITED, "GitHub API rate limit reached. Try again later.")
		update_check_completed.emit(false, "")
		return false

	if response_code == 404:
		has_update_available = false
		latest_version = ""
		release_notes = ""
		_set_status(UpdateStatus.UP_TO_DATE, "No published releases found yet.")
		update_check_completed.emit(false, "")
		return false

	if response_code < 200 or response_code >= 300:
		has_update_available = false
		_set_status(UpdateStatus.ERROR, "GitHub returned HTTP %d." % response_code)
		update_check_completed.emit(false, "")
		return false

	var parsed: Dictionary = parse_release_payload(body_text)
	if not bool(parsed.get("ok", false)):
		has_update_available = false
		_set_status(UpdateStatus.ERROR, str(parsed.get("error", "Invalid release payload.")))
		update_check_completed.emit(false, "")
		return false

	latest_version = str(parsed["version"])
	release_notes = str(parsed["body"])
	release_html_url = str(parsed["html_url"])
	apk_download_url = str(parsed["apk_download_url"])

	if is_newer_version(current_version, latest_version):
		has_update_available = true
		var msg: String = "Update v%s is available." % latest_version
		if not bool(parsed.get("has_apk", false)):
			msg += " (Opens release page)"
		_set_status(UpdateStatus.UPDATE_AVAILABLE, msg)
		update_check_completed.emit(true, latest_version)
		return true

	has_update_available = false
	_set_status(UpdateStatus.UP_TO_DATE, "You are on the latest version (v%s)." % current_version)
	update_check_completed.emit(false, latest_version)
	return false


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var body_text: String = body.get_string_from_utf8()
	apply_release_response(result, response_code, body_text)


func _set_status(new_status: UpdateStatus, message: String) -> void:
	status = new_status
	status_message = message
	status_changed.emit(status, status_message)


static func normalize_semver(raw_version: String) -> PackedInt32Array:
	var s: String = raw_version.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	if s.is_empty():
		return PackedInt32Array()

	# Strip prerelease / build metadata suffixes (e.g. -beta.1, +build12).
	var dash_pos: int = s.find("-")
	if dash_pos >= 0:
		s = s.substr(0, dash_pos)
	var plus_pos: int = s.find("+")
	if plus_pos >= 0:
		s = s.substr(0, plus_pos)

	var parts: PackedStringArray = s.split(".")
	if parts.size() < 2 or parts.size() > 3:
		return PackedInt32Array()

	var result := PackedInt32Array([0, 0, 0])
	for i in range(parts.size()):
		var p: String = parts[i].strip_edges()
		if p.is_empty() or not p.is_valid_int():
			return PackedInt32Array()
		var n: int = p.to_int()
		if n < 0:
			return PackedInt32Array()
		result[i] = n
	return result


static func compare_semver(version_a: String, version_b: String) -> int:
	var a: PackedInt32Array = normalize_semver(version_a)
	var b: PackedInt32Array = normalize_semver(version_b)
	if a.is_empty() or b.is_empty():
		return 0
	for i in range(3):
		if a[i] < b[i]:
			return -1
		if a[i] > b[i]:
			return 1
	return 0


static func is_newer_version(current_ver: String, candidate_tag: String) -> bool:
	var a: PackedInt32Array = normalize_semver(current_ver)
	var b: PackedInt32Array = normalize_semver(candidate_tag)
	if a.is_empty() or b.is_empty():
		return false
	return compare_semver(current_ver, candidate_tag) < 0


static func parse_release_payload(json_text: String) -> Dictionary:
	if json_text.strip_edges().is_empty():
		return {"ok": false, "error": "Empty release response."}
	var json := JSON.new()
	var parse_err: Error = json.parse(json_text)
	if parse_err != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Malformed release JSON."}

	var data: Dictionary = json.data as Dictionary
	var tag_name: String = str(data.get("tag_name", "")).strip_edges()
	var ver_parts: PackedInt32Array = normalize_semver(tag_name)
	if ver_parts.is_empty():
		return {"ok": false, "error": "Release tag is not valid semver: %s" % tag_name}

	var clean_version: String = "%d.%d.%d" % [ver_parts[0], ver_parts[1], ver_parts[2]]
	var body: String = str(data.get("body", "")).strip_edges()
	var html_url: String = str(data.get("html_url", "")).strip_edges()
	var apk_url: String = ""

	var assets_var: Variant = data.get("assets", [])
	if typeof(assets_var) == TYPE_ARRAY:
		var assets: Array = assets_var as Array
		for entry in assets:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var asset_dict: Dictionary = entry as Dictionary
			var asset_name: String = str(asset_dict.get("name", "")).to_lower()
			var dl_url: String = str(asset_dict.get("browser_download_url", "")).strip_edges()
			if asset_name.ends_with(".apk") and not dl_url.is_empty():
				apk_url = dl_url
				break

	return {
		"ok": true,
		"error": "",
		"tag_name": tag_name,
		"version": clean_version,
		"body": body,
		"html_url": html_url,
		"apk_download_url": apk_url,
		"has_apk": not apk_url.is_empty(),
	}
