extends GdUnitTestSuite
## scripts/prerender.sh's pinned-image preflight (plan row P656a, ADR 0053 sections 5 and 9): its
## exit codes, run on a fixture listing of what is "installed" so no Mesa, xvfb or Godot is
## needed. Exit 0 the image is the pin, 3 a tool is missing, 4 a version differs (one line per
## package, expected and found), 2 no arguments. Nothing is rendered or installed.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const SCRIPT: String = "res://scripts/prerender.sh"
const ADR: String = "res://docs/adr/0053-prerendered-terrain-and-buildings.md"
const MESA: String = "25.2.8-0ubuntu0.24.04.5"
const PINNED: Dictionary = {
	"os": "Ubuntu 24.04.5 LTS",
	"godot": "4.7.2.stable.official.ed1daf0bf",
	"python": "3.13",
	"numpy": "2.5.3",
	"pillow": "12.3.0",
	"mesa-vulkan-drivers": MESA,
	"libgl1-mesa-dri": MESA,
	"libglx-mesa0": MESA,
	"libgbm1": MESA,
	"mesa-libgallium": MESA,
	"libllvm20": "1:20.1.2-0ubuntu1~24.04.3",
	"xvfb": "2:21.1.12-1ubuntu1.9",
}

var _dir: String
var _versions: String
var _manifest: String
## How many folders `_private_dir()` has made in this test.
var _subdirs: int = 0


func before_test() -> void:
	_dir = RunDir.make("test_prerender_script")
	_versions = _dir + "/versions.txt"
	_manifest = _dir + "/manifest.tres"
	_subdirs = 0


func after_test() -> void:
	RunDir.remove(_dir)


## Runs `--preflight` against `listing` (name -> version); `tools` is PRERENDER_TOOLS.
func _preflight(listing: Dictionary, tools: String = "bash") -> Dictionary:
	var lines: PackedStringArray = PackedStringArray()
	for name: String in listing:
		lines.append("%s %s" % [name, listing[name]])
	var file: FileAccess = FileAccess.open(_versions, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	var output: Array = []
	var code: int = (
		OS
		. execute(
			"env",
			[
				"PRERENDER_VERSIONS_FILE=" + ProjectSettings.globalize_path(_versions),
				"PRERENDER_TOOLS=" + tools,
				"bash",
				ProjectSettings.globalize_path(SCRIPT),
				"--preflight",
			],
			output,
			true
		)
	)
	return {"code": code, "text": "".join(output)}


func test_the_pinned_image_passes() -> void:
	var run: Dictionary = _preflight(PINNED)
	assert_int(run.code).is_equal(0)
	assert_str(run.text).contains("preflight OK")


func test_a_different_version_exits_4_and_names_the_package_expected_and_found() -> void:
	var listing: Dictionary = PINNED.duplicate()
	listing["libllvm20"] = "1:20.1.2-0ubuntu1~24.04.2"
	listing["numpy"] = "2.4.0"
	var run: Dictionary = _preflight(listing)
	assert_int(run.code).is_equal(4)
	assert_str(run.text).contains(
		"MISMATCH libllvm20: expected 1:20.1.2-0ubuntu1~24.04.3, found 1:20.1.2-0ubuntu1~24.04.2"
	)
	assert_str(run.text).contains("MISMATCH numpy: expected 2.5.3, found 2.4.0")
	assert_str(run.text).not_contains("MISMATCH xvfb")
	assert_str(run.text).not_contains("preflight OK")


func test_a_package_that_is_not_installed_is_a_mismatch_too() -> void:
	var listing: Dictionary = PINNED.duplicate()
	listing.erase("mesa-vulkan-drivers")
	var run: Dictionary = _preflight(listing)
	assert_int(run.code).is_equal(4)
	assert_str(run.text).contains("MISMATCH mesa-vulkan-drivers: expected %s, found (not" % MESA)


func test_godot_must_be_the_pinned_4_7_2() -> void:
	var listing: Dictionary = PINNED.duplicate()
	listing["godot"] = "4.7.3.stable.official.abcdef"
	var run: Dictionary = _preflight(listing)
	assert_int(run.code).is_equal(4)
	assert_str(run.text).contains("MISMATCH godot: expected 4.7.2")


func test_a_missing_tool_has_its_own_exit_code_before_any_version_is_read() -> void:
	var run: Dictionary = _preflight(PINNED, "bash prerender-no-such-tool")
	assert_int(run.code).is_equal(3)
	assert_str(run.text).contains("TOOL MISSING: 'prerender-no-such-tool'")
	assert_str(run.text).not_contains("MISMATCH")


func test_no_argument_is_a_usage_error() -> void:
	var output: Array = []
	var code: int = OS.execute("bash", [ProjectSettings.globalize_path(SCRIPT)], output, true)
	assert_int(code).is_equal(2)


func test_the_pins_in_the_script_are_the_ones_the_adr_names() -> void:
	var adr: String = FileAccess.get_file_as_string(ADR)
	assert_str(adr).is_not_empty()
	for name: String in PINNED:
		if name in ["os", "godot", "python"]:
			continue
		assert_str(adr).contains(PINNED[name])
	var pins: String = FileAccess.get_file_as_string("res://tools/prerender/requirements.txt")
	assert_str(pins).contains("numpy==%s" % PINNED.numpy).contains("Pillow==%s" % PINNED.pillow)
	var script: String = FileAccess.get_file_as_string(SCRIPT)
	for name: String in PINNED:
		if name not in ["numpy", "pillow"]:
			assert_str(script).contains("%s|%s" % [name, PINNED[name].get_slice(".stable", 0)])


func test_check_refuses_another_stamp_with_exit_5_and_compares_nothing() -> void:
	var manifest: FileAccess = FileAccess.open(_manifest, FileAccess.WRITE)
	manifest.store_string('[resource]\nstamp = "Vulkan 1.4.318 - Forward+ - llvmpipe / Mesa 1"\n')
	manifest = null
	var run: Dictionary = _check("Vulkan 1.3 - Forward+ - a real GPU / Mesa 2")
	assert_int(run.code).is_equal(5)
	assert_str(run.text).contains("STAMP differs").contains("this machine 'Vulkan 1.3")
	assert_int(_check("Vulkan 1.4.318 - Forward+ - llvmpipe / Mesa 1").code).is_equal(0)


func _check(stamp: String) -> Dictionary:
	var listing: FileAccess = FileAccess.open(_versions, FileAccess.WRITE)
	for name: String in PINNED:
		listing.store_line("%s %s" % [name, PINNED[name]])
	listing = null
	var output: Array = []
	var code: int = (
		OS
		. execute(
			"env",
			[
				"PRERENDER_VERSIONS_FILE=" + ProjectSettings.globalize_path(_versions),
				"PRERENDER_TOOLS=bash",
				"PRERENDER_STAMP=" + stamp,
				"PRERENDER_SKIP_IMPORT=1",
				"PRERENDER_MANIFEST=" + ProjectSettings.globalize_path(_manifest),
				"bash",
				ProjectSettings.globalize_path(SCRIPT),
				"--check",
			],
			output,
			true
		)
	)
	return {"code": code, "text": "".join(output)}


## Runs the script past the preflight (the pinned fixture listing) with `args`; `env` adds
## NAME=VALUE pairs. The listing is written to a private temp dir of this run.
func _cli(args: Array[String], env: Array[String] = []) -> Dictionary:
	var listing_path: String = _private_dir().path_join("versions.txt")
	var listing: FileAccess = FileAccess.open(listing_path, FileAccess.WRITE)
	for name: String in PINNED:
		listing.store_line("%s %s" % [name, PINNED[name]])
	listing = null
	var full: PackedStringArray = [
		"PRERENDER_VERSIONS_FILE=" + ProjectSettings.globalize_path(listing_path),
		"PRERENDER_TOOLS=bash",
		"PRERENDER_SKIP_IMPORT=1",
	]
	full.append_array(env)
	full.append_array(["bash", ProjectSettings.globalize_path(SCRIPT)])
	full.append_array(args)
	var output: Array = []
	var code: int = OS.execute("env", full, output, true)
	return {"code": code, "text": "".join(output)}


## A fresh folder inside this test's RunDir folder, removed with it by `after_test`.
func _private_dir() -> String:
	_subdirs += 1
	var dir: String = _dir.path_join("cli_%d" % _subdirs)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func test_kit_out_without_a_value_is_a_usage_error_and_bakes_nothing() -> void:
	var cases: Array[Array] = [
		["--kit", "--out"],
		["--kit", "--out", ""],
		["--kit", "--out", "--model", "res://x_detail.tres"],
	]
	for case_args: Array in cases:
		var args: Array[String] = []
		args.assign(case_args)
		var run: Dictionary = _cli(args)
		assert_int(run.code).is_equal(2)
		assert_str(run.text).contains("prerender: --out needs a value").contains("Nothing")
		assert_str(run.text).not_contains("bake_").not_contains("FAILED")


func test_a_value_flag_at_the_end_is_named_too() -> void:
	for flag: String in ["--model", "--exposure", "--publish"]:
		var run: Dictionary = _cli(["--kit", flag] as Array[String])
		assert_int(run.code).is_equal(2)
		assert_str(run.text).contains("prerender: %s needs a value" % flag)


func test_kit_refuses_a_sheet_because_a_piece_has_only_its_model_as_source() -> void:
	var out: String = ProjectSettings.globalize_path(_private_dir())
	var run: Dictionary = _cli(
		["--kit", "--sheet", "res://some_sheet.tres", "--out", out] as Array[String]
	)
	assert_int(run.code).is_equal(2)
	assert_str(run.text).contains("--sheet does not apply to --kit")
	assert_str(run.text).not_contains("bake_").not_contains("FAILED")


func test_an_empty_terrain_dir_exits_2_and_names_the_directory() -> void:
	var empty: String = ProjectSettings.globalize_path(_private_dir())
	var out: String = ProjectSettings.globalize_path(_private_dir())
	var run: Dictionary = _cli(
		["--kit", "--out", out] as Array[String], ["PRERENDER_TERRAIN_DIR=" + empty]
	)
	assert_int(run.code).is_equal(2)
	assert_str(run.text).contains("no terrain model (*_detail.tres) in '%s'" % empty)


func test_an_out_of_the_filesystem_root_is_refused_before_anything_is_written() -> void:
	for out: String in ["/", "//", "/tmp/..", "/tmp/../."]:
		for mode: Array in [
			["--kit"], ["--model", "res://x_detail.tres", "--sheet", "res://y.tres"]
		]:
			var args: Array[String] = []
			args.assign(mode + ["--out", out])
			var run: Dictionary = _cli(args)
			assert_int(run.code).is_equal(2)
			assert_str(run.text).contains("prerender: --out '%s' resolves to '/'" % out)
			assert_str(run.text).not_contains("bake_").not_contains("FAILED")


func test_an_out_of_the_project_dir_or_above_it_is_refused() -> void:
	var project: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	for out: String in [project, project + "/", project + "/tools/..", project.get_base_dir()]:
		var run: Dictionary = _cli(["--kit", "--out", out] as Array[String])
		assert_int(run.code).is_equal(2)
		assert_str(run.text).contains("prerender: --out '%s' resolves to" % out)
		assert_str(run.text).contains("the project dir").not_contains("bake_")
	var relative: Dictionary = _cli(["--kit", "--out", "."] as Array[String])
	assert_int(relative.code).is_equal(2)
	assert_str(relative.text).contains("resolves to '%s'" % project)


func test_fx_refuses_a_sheet_because_a_flipbook_has_only_its_model_as_source() -> void:
	var out: String = ProjectSettings.globalize_path(_private_dir())
	var run: Dictionary = _cli(
		["--fx", "--sheet", "res://some_sheet.tres", "--out", out] as Array[String]
	)
	assert_int(run.code).is_equal(2)
	assert_str(run.text).contains("--sheet does not apply to --fx")
	assert_str(run.text).not_contains("bake_").not_contains("FAILED")


func test_an_empty_fx_dir_exits_2_and_names_the_directory() -> void:
	var empty: String = ProjectSettings.globalize_path(_private_dir())
	var out: String = ProjectSettings.globalize_path(_private_dir())
	var run: Dictionary = _cli(
		["--fx", "--out", out] as Array[String], ["PRERENDER_FX_DIR=" + empty]
	)
	assert_int(run.code).is_equal(2)
	assert_str(run.text).contains("no effect model (*_fx.tres) in '%s'" % empty)


func test_fx_out_without_a_value_is_a_usage_error() -> void:
	var run: Dictionary = _cli(["--fx", "--out"] as Array[String])
	assert_int(run.code).is_equal(2)
	assert_str(run.text).contains("prerender: --out needs a value")


## `--pins` prints the one copy of the pins (P656c2a: `install-prerender.sh` reads it),
## with no tool or version check, so it works on a machine that is not the image yet.
func test_pins_prints_every_pin_once_with_no_check() -> void:
	var output: Array = []
	var code: int = OS.execute(
		"env",
		["PRERENDER_TOOLS=no-such-tool", "bash", ProjectSettings.globalize_path(SCRIPT), "--pins"],
		output,
		true
	)
	assert_int(code).is_equal(0)
	var found: Dictionary = {}
	for line: String in String(output[0]).strip_edges().split("\n"):
		found[line.get_slice("|", 0)] = line.get_slice("|", 1)
	assert_int(found.size()).is_equal(PINNED.size())
	for name: String in PINNED:
		if name != "godot":
			assert_str(found.get(name, "")).override_failure_message(name).is_equal(PINNED[name])
	assert_str(found["godot"]).is_equal("4.7.2")
