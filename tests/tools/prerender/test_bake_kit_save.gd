extends GdUnitTestSuite
## `bake_kit.gd`'s and `bake_model.gd`'s save (P656c review): a piece or frame that cannot be
## saved fails the model with a message naming the file, so `prerender.sh` never exits 0 with a
## PNG missing. Run in a
## child Godot (tests/tools/fixtures/prerender/save_piece_probe.gd), in a private temp dir.

const PROBE: String = "res://tests/tools/fixtures/prerender/save_piece_probe.gd"

var _dir: String = ""


func before_test() -> void:
	_dir = "user://bake_kit_save_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(_dir)


func after_test() -> void:
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file))
	DirAccess.remove_absolute(_dir)


func _probe(path: String, entry: String = "kit") -> Dictionary:
	var launch: PackedStringArray = [
		"--headless",
		"--path",
		ProjectSettings.globalize_path("res://"),
		"--script",
		PROBE,
		"--",
		"--path",
		path,
		entry,
	]
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), launch, output, true)
	return {"code": code, "text": "".join(output)}


func test_a_failed_save_returns_false_and_names_the_file() -> void:
	var path: String = ProjectSettings.globalize_path(_dir).path_join("no_such_dir/rock_base_0.png")
	var run: Dictionary = _probe(path)
	assert_int(run.code).is_equal(1)
	assert_str(run.text).contains("bake_kit: FAILED to save " + path)


func test_a_save_that_works_returns_true_and_writes_the_png() -> void:
	var path: String = ProjectSettings.globalize_path(_dir).path_join("rock_base_0.png")
	var run: Dictionary = _probe(path)
	assert_int(run.code).is_equal(0)
	assert_bool(FileAccess.file_exists(path)).is_true()
	assert_str(run.text).not_contains("FAILED")


func test_a_failed_frame_save_of_bake_model_returns_false_and_names_the_file() -> void:
	var path: String = ProjectSettings.globalize_path(_dir).path_join(
		"no_such_dir/tank_hull_d06.png"
	)
	var run: Dictionary = _probe(path, "model")
	assert_int(run.code).is_equal(1)
	assert_str(run.text).contains("bake_model: FAILED to save " + path)


func test_a_frame_save_of_bake_model_that_works_writes_the_png() -> void:
	var path: String = ProjectSettings.globalize_path(_dir).path_join("tank_hull_d06.png")
	var run: Dictionary = _probe(path, "model")
	assert_int(run.code).is_equal(0)
	assert_bool(FileAccess.file_exists(path)).is_true()
	assert_str(run.text).not_contains("FAILED")
