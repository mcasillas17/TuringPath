@tool
extends EditorPlugin

var _export_plugin: AndroidExportPlugin

func _enter_tree() -> void:
	_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(_export_plugin)

func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null

class AndroidExportPlugin extends EditorExportPlugin:
	const PLUGIN_NAME := "TuringAndroid"
	const OPT_APP_ID := "turing_android/play_games_app_id"
	const OPT_SUPPRESS_PROFILE := "turing_android/suppress_profile_creation"

	func _get_name() -> String:
		return PLUGIN_NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_export_options(platform: EditorExportPlatform) -> Array[Dictionary]:
		if not _supports_platform(platform):
			return []
		return [
			{
				"option": {
					"name": OPT_APP_ID,
					"type": TYPE_STRING,
				},
				"default_value": "",
			},
			{
				"option": {
					"name": OPT_SUPPRESS_PROFILE,
					"type": TYPE_BOOL,
				},
				"default_value": false,
			},
		]

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not _supports_platform(platform):
			return PackedStringArray()
		var relative := "turing_android/bin/debug/TuringAndroid-debug.aar" if debug else "turing_android/bin/release/TuringAndroid-release.aar"
		if FileAccess.file_exists("res://addons/" + relative):
			return PackedStringArray([relative])
		push_warning("TuringAndroid AAR missing at res://addons/%s. Build it with Gradle before exporting AAB." % relative)
		return PackedStringArray()

	func _get_android_dependencies(platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not _supports_platform(platform):
			return PackedStringArray()
		return PackedStringArray([
			"com.google.android.gms:play-services-games-v2:21.0.0",
			"androidx.credentials:credentials:1.5.0",
			"androidx.credentials:credentials-play-services-auth:1.5.0",
			"com.google.android.libraries.identity.googleid:googleid:1.1.1",
			"org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0",
		])

	func _get_android_manifest_application_element_contents(platform: EditorExportPlatform, _debug: bool) -> String:
		if not _supports_platform(platform):
			return ""
		var blocks := PackedStringArray()
		var app_id := str(get_option(OPT_APP_ID)).strip_edges()
		if app_id.is_empty():
			app_id = OS.get_environment("TURING_PLAY_GAMES_APP_ID").strip_edges()
		if not app_id.is_empty() and app_id.is_valid_int():
			# Backslash-space forces AAPT to keep 12-digit Play Games IDs as String instead of 32-bit int.
			blocks.append(
				'<meta-data android:name="com.google.android.gms.games.APP_ID" android:value="\\ %s" />' % app_id
			)
		if bool(get_option(OPT_SUPPRESS_PROFILE)):
			blocks.append(
				'<meta-data android:name="com.google.android.gms.games.SUPPRESS_GAME_PROFILE_CREATION" android:value="true" />'
			)
		return "\n".join(blocks)
