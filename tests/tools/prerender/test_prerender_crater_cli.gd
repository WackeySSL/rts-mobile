extends GdUnitTestSuite
## `scripts/prerender.sh --crater`'s usage errors (plan row P761): the crater sheet's sources are
## every model in the crater dir, so `--sheet` and `--model` are refused, and an empty dir is named.
## Exit 2 each, before any bake. Runs past the preflight on the pinned fixture listing of
## test_prerender_script.gd.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const ScriptTests: GDScript = preload("res://tests/tools/prerender/test_prerender_script.gd")
const SCRIPT: String = "res://scripts/prerender.sh"

var _dir: String
var _subdirs: int = 0


func before_test() -> void:
	_dir = RunDir.make("test_prerender_crater_cli")
	_subdirs = 0


func after_test() -> void:
	RunDir.remove(_dir)


func test_crater_refuses_a_sheet_or_a_model_because_its_sources_are_the_crater_dir() -> void:
	var out: String = ProjectSettings.globalize_path(_private_dir())
	for flag: String in ["--sheet", "--model"]:
		var run: Dictionary = _cli(["--crater", flag, "res://some.tres", "--out", out])
		assert_int(run.code).override_failure_message(run.text).is_equal(2)
		assert_str(run.text).contains("do not apply to --crater")
		assert_str(run.text).not_contains("bake_").not_contains("FAILED")


func test_two_mode_flags_are_refused_before_any_bake() -> void:
	var out: String = ProjectSettings.globalize_path(_private_dir())
	for modes: Array in [["--fx", "--crater"], ["--kit", "--crater"], ["--crater", "--fx"]]:
		var args: Array[String] = []
		args.assign(modes + ["--out", out])
		var run: Dictionary = _cli(args)
		assert_int(run.code).override_failure_message(run.text).is_equal(2)
		assert_str(run.text).contains("one mode at a time")
		assert_str(run.text).not_contains("bake_")


func test_an_empty_crater_dir_exits_2_and_names_the_directory() -> void:
	var empty: String = ProjectSettings.globalize_path(_private_dir())
	var out: String = ProjectSettings.globalize_path(_private_dir())
	var run: Dictionary = _cli(["--crater", "--out", out], ["PRERENDER_CRATER_DIR=" + empty])
	assert_int(run.code).is_equal(2)
	assert_str(run.text).contains("no crater model (*.tres) in '%s'" % empty)


func _cli(args: Array[String], env: Array[String] = []) -> Dictionary:
	var listing_path: String = _private_dir().path_join("versions.txt")
	var listing: FileAccess = FileAccess.open(listing_path, FileAccess.WRITE)
	for name: String in ScriptTests.PINNED:
		listing.store_line("%s %s" % [name, ScriptTests.PINNED[name]])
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


func _private_dir() -> String:
	_subdirs += 1
	var dir: String = _dir.path_join("cli_%d" % _subdirs)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir
