extends SceneTree
## Calls `bake_kit.gd`'s `save_piece` on a 4 x 4 image at `--path P` in a child Godot, so the
## engine's own "ERROR:" line for a failed save stays out of the test run's log. Exit 0 when the
## save worked, 1 when it failed (test_bake_kit_save.gd).


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--path")
	var path: String = args[at + 1] if at >= 0 and at + 1 < args.size() else ""
	var kit: GDScript = load("res://tools/prerender/bake_kit.gd")
	var piece: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	quit(0 if kit.save_piece(piece, path) else 1)
