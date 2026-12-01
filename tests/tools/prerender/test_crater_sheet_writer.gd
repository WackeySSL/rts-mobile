extends GdUnitTestSuite
## tools/prerender/crater_sheet.py (plan row P761): the posted frames laid at their rects of
## `sheet.json`, and the refusals (exit 7, nothing written): a frame of another size than its rect,
## a missing frame, overlapping rects and ink on a frame's edge. Frames are made in code here
## (filled discs, not art); it runs `python3 -I` with the pins of tools/prerender/requirements.txt.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const WRITER: String = "res://tools/prerender/crater_sheet.py"

var _root: String


func before_test() -> void:
	_root = RunDir.make("test_crater_sheet_writer")
	DirAccess.make_dir_recursive_absolute(_root.path_join("post"))


func after_test() -> void:
	RunDir.remove(_root)


func _frame(id: String, size: Vector2i, radius: float, at: Vector2 = Vector2(-1, -1)) -> void:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var centre: Vector2 = at if at.x >= 0.0 else Vector2(size) * 0.5
	for y: int in size.y:
		for x: int in size.x:
			if Vector2(x + 0.5, y + 0.5).distance_to(centre) <= radius:
				image.set_pixel(x, y, Color(0.3, 0.25, 0.2, 1.0))
	image.save_png(_root.path_join("post/%s.png" % id))


func _spec(cells: Dictionary, size: Vector2i = Vector2i(48, 24)) -> void:
	var data: Dictionary = {"name": "craters.png", "size": [size.x, size.y], "cells": cells}
	var file: FileAccess = FileAccess.open(_root.path_join("sheet.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _write() -> Dictionary:
	var output: Array = []
	var code: int = OS.execute(
		"python3",
		["-I", ProjectSettings.globalize_path(WRITER), ProjectSettings.globalize_path(_root)],
		output,
		true
	)
	return {"code": code, "text": "".join(output)}


func test_the_frames_are_laid_at_their_rects() -> void:
	_frame("big", Vector2i(32, 24), 6.0)
	_frame("small", Vector2i(16, 12), 3.0)
	_spec({"big": [0, 0, 32, 24], "small": [32, 12, 16, 12]})
	var run: Dictionary = _write()
	assert_int(run.code).is_equal(0)
	var sheet: Image = Image.new()
	sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(_root.path_join("strip/craters.png")))
	assert_vector(Vector2(sheet.get_size())).is_equal(Vector2(48, 24))
	assert_float(sheet.get_pixel(16, 12).a).is_equal(1.0)
	assert_float(sheet.get_pixel(40, 18).a).is_equal(1.0)
	assert_float(sheet.get_pixel(40, 4).a).is_equal(0.0)  # Above the small rect: nothing.


func test_a_misfit_a_missing_frame_an_overlap_and_edge_ink_are_refused() -> void:
	_frame("big", Vector2i(32, 24), 6.0)
	_frame("edge", Vector2i(16, 12), 3.0, Vector2(15.5, 6.0))
	_frame("wrong", Vector2i(10, 10), 2.0)
	_spec(
		{
			"big": [0, 0, 32, 24],
			"edge": [32, 0, 16, 12],
			"wrong": [32, 12, 16, 12],
			"gone": [40, 12, 8, 8],
		}
	)
	var run: Dictionary = _write()
	assert_int(run.code).is_equal(7)
	assert_str(run.text).contains("REFUSED edge: ").contains("ink on its edge")
	assert_str(run.text).contains("REFUSED wrong: 10x10, its rect is 16x12")
	assert_str(run.text).contains("REFUSED gone: no frame")
	assert_bool(FileAccess.file_exists(_root.path_join("strip/craters.png"))).is_false()
	_spec({"big": [0, 0, 32, 24], "edge": [16, 0, 16, 12]})
	_frame("edge", Vector2i(16, 12), 3.0)
	assert_str(_write().text).contains("REFUSED edge: its rect overlaps another")
