extends Node
## Scratch (proof branch only): row 112, the Settings tabs at the floors.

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
	UiScale.set_override(UiMetrics.create("Android", 320, 1.0, 1.0, size, Rect2i()))
	if not MenuRoutes.shared.has(MenuRoutes.SETTINGS):
		MenuRoutesDefaults.register(MenuRoutes.shared)
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var stack: MenuStack = menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	MenuBackdrop.attach(stack)
	stack.push(MoreLevel.new())
	var screen: SettingsScreen = SettingsScreen.new()
	screen.in_match = func() -> bool: return false
	stack.push(screen)
	var tag: String = ("portrait" if size.y > size.x else "landscape") + "-" + OS.get_environment("SHOT_TAG")
	for index: int in screen.tabs.get_child_count():
		screen.tabs.select(index)
		for _f: int in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path: String = _out.path_join("%s-tab%d.png" % [tag, index])
		get_viewport().get_texture().get_image().save_png(path)
		print("settings_shots: ", path)
	get_tree().quit()
