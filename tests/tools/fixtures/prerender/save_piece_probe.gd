extends SceneTree
## Saves a 4 x 4 image at `--path P` through `bake_kit.gd`'s `save_piece` (or, with
## `--entry model`, `bake_model.gd`'s `save_frame`) in a child Godot, so the engine's own "ERROR:"
## line for a failed save stays out of the test run's log. Exit 0 when the save worked, 1 when it
## failed (test_bake_kit_save.gd).


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--path")
	var path: String = args[at + 1] if at >= 0 and at + 1 < args.size() else ""
	var piece: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var saved: bool = false
	if args.has("model"):
		var bake: GDScript = load("res://tools/prerender/bake_model.gd")
		saved = bake.save_frame(piece, path)
	else:
		var kit: GDScript = load("res://tools/prerender/bake_kit.gd")
		saved = kit.save_piece(piece, path)
	quit(0 if saved else 1)
