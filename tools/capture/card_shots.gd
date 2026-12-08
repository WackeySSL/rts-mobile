extends Node
## Scratch (proof branch only): row 107, the economy card open over the group column.

var _out: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	if _out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var size: Vector2i = get_window().size
	UiScale.set_override(UiMetrics.create("Android", 320, 1.0, 1.0, size, Rect2i()))
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	add_child(main)
	for _f: int in 30:
		await get_tree().process_frame
	(main.get_node("Hud/HudStateFeed") as HudStateFeed).state.open(HudState.Unfold.ECONOMY)
	for _f: int in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var tag: String = "portrait" if size.y > size.x else "landscape"
	var path: String = _out.path_join("%s-%s.png" % [tag, OS.get_environment("SHOT_TAG")])
	get_viewport().get_texture().get_image().save_png(path)
	print("card_shots: ", path)
	get_tree().quit()
