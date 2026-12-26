extends GutTest

## Headless GUT tests for UpdateManager:
## strict semver comparison, GitHub Release JSON parsing, missing APK fallback,
## rate limit handling, and offline/timeout resilience.

const UM_SCRIPT: Script = preload("res://scripts/autoload/update_manager.gd")
var _um: Node = null


func before_each() -> void:
	_um = UM_SCRIPT.new()
	add_child_autofree(_um)
	_um.current_version = "0.1.0"


func test_strict_semver_comparison() -> void:
	assert_eq(UM_SCRIPT.compare_semver("0.1.0", "0.1.0"), 0)
	assert_eq(UM_SCRIPT.compare_semver("v0.1.0", "0.1.0"), 0)
	assert_eq(UM_SCRIPT.compare_semver("0.1.0", "v0.1.1"), -1)
	assert_eq(UM_SCRIPT.compare_semver("0.1.10", "0.1.2"), 1)
	assert_eq(UM_SCRIPT.compare_semver("0.2.0", "0.1.9"), 1)
	assert_eq(UM_SCRIPT.compare_semver("1.0.0", "v0.99.99"), 1)

	assert_false(UM_SCRIPT.is_newer_version("0.1.0", "v0.1.0"))
	assert_false(UM_SCRIPT.is_newer_version("0.1.0", "v0.0.9"))
	assert_false(UM_SCRIPT.is_newer_version("0.2.0", "0.1.5"))
	assert_true(UM_SCRIPT.is_newer_version("0.1.0", "v0.1.1"))
	assert_true(UM_SCRIPT.is_newer_version("0.1.0", "v0.2.0-beta.1"))
	assert_false(UM_SCRIPT.is_newer_version("0.1.0", "invalid-tag"))


func test_parse_github_release_json_with_apk() -> void:
	var payload: String = JSON.stringify({
		"tag_name": "v0.2.0",
		"body": "- Added coastal storms\n- Fixed lantern alignment",
		"html_url": "https://github.com/example/tidewood/releases/tag/v0.2.0",
		"assets": [
			{
				"name": "checksums.txt",
				"browser_download_url": "https://example.com/checksums.txt",
			},
			{
				"name": "Tidewood-v0.2.0-arm64.apk",
				"browser_download_url": "https://github.com/example/tidewood/releases/download/v0.2.0/Tidewood-v0.2.0-arm64.apk",
			},
		],
	})

	var found: bool = _um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 200, payload)
	assert_true(found)
	assert_true(_um.has_update_available)
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.UPDATE_AVAILABLE)
	assert_eq(_um.latest_version, "0.2.0")
	assert_string_contains(_um.release_notes, "coastal storms")
	assert_eq(_um.apk_download_url, "https://github.com/example/tidewood/releases/download/v0.2.0/Tidewood-v0.2.0-arm64.apk")
	assert_eq(_um.get_download_url(), _um.apk_download_url)


func test_missing_apk_falls_back_to_html_url() -> void:
	var payload: String = JSON.stringify({
		"tag_name": "v0.1.2",
		"body": "Notes without binary yet.",
		"html_url": "https://github.com/example/tidewood/releases/tag/v0.1.2",
		"assets": [],
	})

	var found: bool = _um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 200, payload)
	assert_true(found)
	assert_eq(_um.apk_download_url, "")
	assert_eq(_um.get_download_url(), "https://github.com/example/tidewood/releases/tag/v0.1.2")
	assert_string_contains(_um.status_message, "release page")


func test_same_or_older_tag_does_not_trigger_update() -> void:
	var same_payload: String = JSON.stringify({
		"tag_name": "v0.1.0",
		"body": "Current build",
		"html_url": "https://github.com/example/tidewood/releases/tag/v0.1.0",
		"assets": [],
	})
	assert_false(_um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 200, same_payload))
	assert_false(_um.has_update_available)
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.UP_TO_DATE)

	var old_payload: String = JSON.stringify({
		"tag_name": "v0.0.8",
		"body": "Older build",
		"html_url": "https://github.com/example/tidewood/releases/tag/v0.0.8",
		"assets": [],
	})
	assert_false(_um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 200, old_payload))
	assert_false(_um.has_update_available)


func test_offline_timeout_rate_limit_and_malformed_json() -> void:
	assert_false(_um.apply_release_response(HTTPRequest.RESULT_CANT_RESOLVE, 0, ""))
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.OFFLINE)

	assert_false(_um.apply_release_response(HTTPRequest.RESULT_TIMEOUT, 0, ""))
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.OFFLINE)
	assert_string_contains(_um.status_message, "timed out")

	assert_false(_um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 403, "{}"))
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.RATE_LIMITED)

	assert_false(_um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 404, "{}"))
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.UP_TO_DATE)

	assert_false(_um.apply_release_response(HTTPRequest.RESULT_SUCCESS, 200, "{not valid json"))
	assert_eq(_um.status, UM_SCRIPT.UpdateStatus.ERROR)


func test_app_version_syncs_with_project_settings() -> void:
	var expected: String = str(ProjectSettings.get_setting("application/config/version", ""))
	assert_eq(GameConfig.APP_VERSION, expected)
	assert_true(not expected.is_empty())
