extends GdUnitTestSuite
## The boot splash facts of ArtIntro (ADR 0043 section 2, ADR 0058 section 2, plan row SP3) and the
## brand SVGs: the engine's Cover stretch and colour, the Android 12 system splash colour of every
## Android preset and the web shell's Cover rule. P520's icon-layer intro retired in SP3.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const BRAND_DIR: String = "res://assets/art/brand/"
## The SHA-256 of the brand SVGs as the main lead committed them (P520a), byte for byte.
const BRAND_SHA256: Dictionary[String, String] = {
	"appcode_wordmark_white.svg":
	"cdab9f39198ea504cb04b686393617ce3e8bd2a17d9221353dae8db2dc7ab2af",
	"appcode_mark_white.svg": "5595355e3efedf0100761d75bbf06f4e88f85a7ebc3191ddb66bd878c1b26a97",
}
const MIN_BRAND_SCAN_FILES: int = 100
const PRESETS: String = "res://export_presets.cfg"
const SETTINGS: String = "res://data/intro_settings.tres"
## The retired P520 files: none may come back.
const RETIRED: Array[String] = [
	"res://assets/art/svg/intro",
	"res://assets/art/splash/boot_splash.png",
	"res://tools/artgen/gen_intro.gd",
	"res://scripts/gen-intro.sh",
]

## The only files that may name the brand folder, both offline tools that no export preset packs:
## the splash generator renders the wordmark into the boot splash PNG (SP2a), and the video card
## scene (plan row V3) draws it unmodified, scaled only, into the store videos' frames
## (`tools/capture/` is excluded from every preset).
const BRAND_READERS: Array[String] = [
	"res://tools/artgen/splash_keyart.gd",
	"res://tools/capture/cards/CardLayer.gd",
]


func test_the_brand_svgs_are_the_main_leads_files_unmodified() -> void:
	for file_name: String in BRAND_SHA256:
		var path: String = BRAND_DIR + file_name
		assert_str(FileAccess.get_sha256(path)).override_failure_message(path).is_equal(
			BRAND_SHA256[file_name]
		)


func test_the_brand_textures_are_never_loaded_at_runtime() -> void:
	# They import at 2048 px: only the baked splash PNG may be referenced by the game. The tools of
	# BRAND_READERS read them offline; nothing else in the project, its settings, its tools or its
	# addons may name them.
	var offenders: Array[String] = []
	var scanned: int = 0
	var files: Array[String] = ["res://project.godot", "res://export_presets.cfg"]
	for dir: String in ["game", "scenes", "data", "tools", "addons"]:
		for extension: String in [".gd", ".tscn", ".tres", ".cfg", ".gdextension", ".json"]:
			files.append_array(FileScan.list_files("res://" + dir, extension))
	for path: String in files:
		if BRAND_READERS.has(path):
			continue
		scanned += 1
		var text: String = FileAccess.get_file_as_string(path)
		if path == "res://export_presets.cfg":
			# An exclude_filter line may name the brand folder (it keeps it out of every pack);
			# any other line naming it (an include, a launcher icon) is a runtime use.
			var kept: PackedStringArray = []
			for line: String in text.split("\n"):
				if not line.begins_with("exclude_filter="):
					kept.append(line)
			text = "\n".join(kept)
		if text.contains("art/brand/"):
			offenders.append(path)
	assert_int(scanned).is_greater(MIN_BRAND_SCAN_FILES)
	assert_array(offenders).is_empty()


func test_the_boot_splash_settings_are_godots_cover_mode_and_the_splash_colour() -> void:
	# `Cover` is index 4 of the property's own enum hint in Godot 4.7.2 (ADR 0058 section 2).
	var found: bool = false
	for info: Dictionary in ProjectSettings.get_property_list():
		if info["name"] == "application/boot_splash/stretch_mode":
			found = true
			var modes: PackedStringArray = String(info["hint_string"]).split(",")
			assert_str(modes[ArtIntro.BOOT_SPLASH_STRETCH_COVER]).is_equal("Cover")
	assert_bool(found).is_true()
	assert_str(ArtIntro.BOOT_SPLASH_SETTINGS["application/boot_splash/bg_color"]).is_equal(
		ArtIntro.SPLASH_BG
	)
	assert_str(ArtIntro.BOOT_SPLASH_SETTINGS["application/boot_splash/image"]).is_equal(
		(load(SETTINGS) as IntroSettings).keyart_splash_path
	)


func test_every_android_preset_gives_the_system_splash_the_splash_colour() -> void:
	var config: ConfigFile = _presets()
	var android: int = 0
	for section: String in config.get_sections():
		if (
			not section.ends_with(".options")
			or not config.has_section_key(section.trim_suffix(".options"), "platform")
		):
			continue
		if config.get_value(section.trim_suffix(".options"), "platform") != "Android":
			continue
		android += 1
		var color: Variant = config.get_value(section, ArtIntro.ANDROID_SPLASH_COLOR_KEY, null)
		assert_bool(color is Color).override_failure_message(section).is_true()
		if color is Color:
			assert_str("#" + (color as Color).to_html(false).to_upper()).is_equal(
				ArtIntro.SPLASH_BG
			)
	assert_int(android).is_equal(3)


func test_the_web_shell_shows_the_loading_picture_with_cover() -> void:
	var config: ConfigFile = _presets()
	var web: int = 0
	for section: String in config.get_sections():
		var preset: String = section.trim_suffix(".options")
		if section == preset or config.get_value(preset, "platform", "") != "Web":
			continue
		web += 1
		assert_str(config.get_value(section, "html/custom_html_shell", "")).is_empty()
		assert_str(str(config.get_value(section, "html/head_include", ""))).contains(
			ArtIntro.WEB_SPLASH_COVER_CSS
		)
	assert_int(web).is_greater(0)
	# The web bar fills in the intro bar's colours.
	var intro: IntroSettings = load(SETTINGS) as IntroSettings
	for color: Color in [intro.bar_from_color, intro.bar_to_color]:
		assert_str(ArtIntro.WEB_SPLASH_COVER_CSS).contains("#" + color.to_html(false))


func test_the_icon_layer_intro_stays_retired() -> void:
	for path: String in RETIRED:
		(
			assert_bool(FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path))
			. override_failure_message(path)
			. is_false()
		)


func _presets() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	assert_int(config.load(PRESETS)).is_equal(OK)
	return config
