extends Node
const SUITE_PATH: String = "res://addons/gdUnit4/src/GdUnitTestSuite.gd"

func _ready() -> void:
	var profiles: GDScript = load("res://tests/support/ui_profiles.gd")
	var menu_rig: GDScript = load("res://tests/support/menu_rig.gd")
	var rig: GDScript = load("res://tests/ui/support/match_rig.gd")
	var flow_s: GDScript = load("res://tests/ui/support/fake_menu_flow.gd")
	var prog_s: GDScript = load("res://game/meta/progression_service.gd")
	var save_s: GDScript = load("res://game/meta/save_service.gd")
	var audio_s: GDScript = load("res://tests/ui/support/fake_audio.gd")
	var suite: Node = (load(SUITE_PATH) as GDScript).new()
	add_child(suite)
	menu_rig.begin()
	var save: Node = save_s.new()
	DirAccess.make_dir_recursive_absolute("user://r273")
	save.call("set_path_override", "user://r273/save.cfg")
	var prog: Node = prog_s.new()
	prog.call("bind", save, null)
	save.call("set_section", &"progress", {"xp": 110})
	for name: StringName in [&"review_phone", &"review_phone_portrait"]:
		var m: UiMetrics = profiles.review_phone()[name]
		get_window().size = m.window_size
		UiScale.set_override(m)
		await get_tree().process_frame
		var menu: Control = (load("res://scenes/menu/menu.tscn") as PackedScene).instantiate()
		add_child(menu)
		await get_tree().process_frame
		var stack: MenuStack = menu.find_children("*", "MenuStack", true, false)[0] as MenuStack
		var screen: RankScreen = RankScreen.new()
		screen.progression = prog
		stack.push(screen)
		for i: int in 12:
			await get_tree().process_frame
		await _save("rank-%s" % name)
		menu.free()
		await get_tree().process_frame
		var main: Node = await rig.open(suite)
		var rs: ResultScreen = main.get_node("Hud/ResultScreen")
		var flow: Node = flow_s.new()
		flow.runner = main.get_node("MatchRunner")
		flow.award = XpAward.new()
		flow.award.base_xp = 110
		rs.flow = flow
		rs.progression = prog
		rs.audio = audio_s.new()
		(main.get_node("MatchRunner") as MatchRunner).run_ticks(60)
		rig.end(main, [2])
		await get_tree().process_frame
		rs.settle()
		for i: int in 6:
			await get_tree().process_frame
		await _save("result-%s" % name)
		main.free()
		await get_tree().process_frame
	get_tree().quit()

func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png("/tmp/claude-0/s/669082184132/scratchpad/r273/now-%s.png" % label)
	print("saved ", label, image.get_size())
