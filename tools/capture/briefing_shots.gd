extends Node
## Scratch (proof branch only): NS15 Briefing shots at the floors.

const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"

var _out: String = ""
var _catalog: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--catalog="):
			_catalog = arg.trim_prefix("--catalog=")
	if _out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var size: Vector2i = get_window().size
	var portrait: bool = size.y > size.x
	UiScale.set_override(UiMetrics.create("Android", 320, 1.0, 1.0, size, Rect2i()))
	var dir: String = "user://missions_shots_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var save: Node = (load(SAVE_SCRIPT) as GDScript).new()
	save.call("set_path_override", dir.path_join("save.cfg"))
	var progression: Node = (load(SERVICE_SCRIPT) as GDScript).new()
	add_child(save)
	add_child(progression)
	var catalog: MissionCatalog = null
	if not _catalog.is_empty():
		catalog = (load(_catalog) as GDScript).call("catalog", 9)
	progression.call("bind", save, null, null, catalog)
	var book: MissionBook = progression.get("missions") as MissionBook
	var progress: MissionProgress = book.progress()
	var first: MissionChapterDef = book.catalog.chapters[0]
	progress.record_win(first.missions[0].id, 3, 1000, 0, 0)
	progress.record_win(first.missions[1].id, 2, 1000, 0, 0)
	save.call("set_section", MissionProgress.SECTION, progress.to_section())
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var stack: MenuStack = menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	MenuBackdrop.attach(stack)
	stack.push(PlayLevel.new())
	var screen: MissionsScreen = MissionsScreen.new()
	screen.progression = progression
	stack.push(screen)
	for _f: int in 4:
		await get_tree().process_frame
	var mission: int = int(OS.get_environment("SHOT_MISSION")) if OS.get_environment("SHOT_MISSION") != "" else 2
	var def: MissionDef = book.catalog.chapters[0].missions[mission]
	screen.open_mission(def)
	for _f: int in 6:
		await get_tree().process_frame
	var briefing: MissionBriefing = stack.current() as MissionBriefing
	var tag: String = "%s-%s" % ["portrait" if portrait else "landscape", def.id]
	for tab: int in 2:
		briefing.tabs.select(tab)
		for _f: int in 6:
			await get_tree().process_frame
		var page: int = 0
		while true:
			await RenderingServer.frame_post_draw
			var path: String = _out.path_join("%s-tab%d-p%d.png" % [tag, tab, page + 1])
			get_viewport().get_texture().get_image().save_png(path)
			print("briefing_shots: ", path)
			if not briefing.pager.visible or briefing.pager_next.disabled:
				break
			briefing.pager_next.pressed.emit()
			page += 1
			for _f: int in 4:
				await get_tree().process_frame
	get_tree().quit()
