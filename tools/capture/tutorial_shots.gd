extends Node
## Scratch (proof branch only): NS19 Tutorial shots at the floors.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"

var _out: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	if _out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var size: Vector2i = get_window().size
	var portrait: bool = size.y > size.x
	UiScale.set_override(UiMetrics.create("Android", 320, 1.0, 1.0, size, Rect2i()))
	var dir: String = "user://tutorial_shots_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	SaveService.set_path_override(dir.path_join("save.cfg"))
	var done: bool = OS.get_environment("SHOT_DONE") != ""
	if done:
		SaveService.set_section(&"tutorial", {"done": PackedStringArray(["basics"])})
		SaveService.set_section(&"progress", {"xp": 40, "lessons": ["basics"]})
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var stack: MenuStack = menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	MenuBackdrop.attach(stack)
	stack.push(PlayLevel.new())
	var screen: TutorialScreen = TutorialScreen.new()
	stack.push(screen)
	for _f: int in 6:
		await get_tree().process_frame
	var tag: String = ("portrait" if portrait else "landscape") + ("-basics-done" if done else "")
	var page: int = 0
	while true:
		await RenderingServer.frame_post_draw
		var path: String = _out.path_join("%s-p%d.png" % [tag, page + 1])
		get_viewport().get_texture().get_image().save_png(path)
		print("tutorial_shots: ", path)
		if not screen.pager.visible or screen.pager_next.disabled:
			break
		screen.pager_next.pressed.emit()
		page += 1
		for _f: int in 4:
			await get_tree().process_frame
	get_tree().quit()
