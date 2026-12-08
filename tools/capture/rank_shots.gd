extends Node
## Scratch (not committed): NS16 Rank tab shots at the floors.

const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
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
	var dp: float = 3.0
	var dp_size: Vector2i = Vector2i(roundi(size.x / dp), roundi(size.y / dp))
	UiScale.set_override(UiMetrics.create("Android", 320, 1.0, 1.0, size, Rect2i()))
	var dir: String = "user://rank_shots_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var save: Node = (load(SAVE_SCRIPT) as GDScript).new()
	save.call("set_path_override", dir.path_join("save.cfg"))
	var progression: Node = (load(SERVICE_SCRIPT) as GDScript).new()
	add_child(save)
	add_child(progression)
	progression.call("bind", save, null)
	save.call("set_section", &"progress", {"xp": 330})
	save.call("set_section", &"tutorial", {"done": ["basics", "support"]})
	(
		save
		. call(
			"set_section",
			&"career",
			{
				"format": 1,
				"finished": 9,
				"wins": 5,
				"play_ticks": 15 * 4300,
				"best_win_ticks": 15 * 512,
				"wins_grid": {"kestrel_flats": {"easy": 3, "normal": 1}, "map_2": {"easy": 1}},
				"wins_faction": {"fossil": 4, "renew": 1},
				"earned": ["briefed", "first_sortie", "ground_won", "warm_up", "even_footing"],
			}
		)
	)
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var stack: MenuStack = menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	MenuBackdrop.attach(stack)
	var below: MenuScreen = MoreLevel.new()
	stack.push(below)
	var rank: RankScreen = RankScreen.new()
	rank.progression = progression
	stack.push(rank)
	var tag: String = "%s-%dx%d" % ["portrait" if portrait else "landscape", dp_size.x, dp_size.y]
	for tab: int in 3:
		rank.tabs.select(tab)
		for _f: int in 6:
			await get_tree().process_frame
		var page: int = 0
		while true:
			await RenderingServer.frame_post_draw
			var path: String = _out.path_join("%s-tab%d-p%d.png" % [tag, tab, page + 1])
			get_viewport().get_texture().get_image().save_png(path)
			print("rank_shots: ", path)
			if not rank.pager.visible or rank.pager_next.disabled:
				break
			rank.pager_next.pressed.emit()
			page += 1
			for _f: int in 4:
				await get_tree().process_frame
	get_tree().quit()
