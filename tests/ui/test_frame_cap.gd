extends GdUnitTestSuite
## The frame cap per screen (review row PERF1a): 60 in a match scene (main.tscn and the perf arena,
## each with its MatchRunner), 30 on the main menu, unchanged for any other scene (the boot intro);
## the menu flow applies it on every scene change. `Engine.max_fps` is global, so every case puts
## back the cap it found (a 30 left behind would slow every later suite's frames).

const MAIN_SCENE: String = "res://scenes/main.tscn"
const BOOT_SCENE: String = "res://scenes/boot.tscn"
const PERF_ARENA_SCENE: String = "res://scenes/dev/perf_arena.tscn"
const FLOW_SCRIPT: String = "res://game/ui/menu/menu_flow_service.gd"
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")

var _before: int = 0


## The main scene is instantiated (never added): the menu rig's rule still holds for it.
func before_test() -> void:
	_before = Engine.max_fps
	MenuRig.begin()


func after_test() -> void:
	Engine.max_fps = _before
	MenuRig.end()


func test_each_screen_has_its_cap() -> void:
	assert_int(FrameCap.fps_for(_scene(MAIN_SCENE))).is_equal(60)
	assert_int(FrameCap.fps_for(_scene(PERF_ARENA_SCENE))).is_equal(60)
	assert_int(FrameCap.fps_for(_scene(FrameCap.MENU_SCENE))).is_equal(30)
	assert_int(FrameCap.fps_for(_scene(BOOT_SCENE))).is_equal(FrameCap.KEEP)
	assert_int(FrameCap.fps_for(null)).is_equal(FrameCap.KEEP)
	# The menu the flow changes to is the one capped at 30.
	var flow: GDScript = load(FLOW_SCRIPT) as GDScript
	assert_str(flow.get_script_constant_map()["MENU_SCENE"]).is_equal(FrameCap.MENU_SCENE)


## Menu, then a match (a start, or a resume from the menu), then the menu again: 30, 60, 30; a
## scene that keeps the cap leaves the last one in force.
func test_the_cap_follows_the_scene_and_returns_to_60_for_a_match() -> void:
	Engine.max_fps = 0
	assert_int(FrameCap.apply(_scene(FrameCap.MENU_SCENE))).is_equal(30)
	assert_int(FrameCap.apply(_scene(MAIN_SCENE))).is_equal(60)
	assert_int(Engine.max_fps).is_equal(60)
	assert_int(FrameCap.apply(_scene(FrameCap.MENU_SCENE))).is_equal(30)
	assert_int(FrameCap.apply(_scene(BOOT_SCENE))).is_equal(30)
	assert_int(FrameCap.apply(_scene(MAIN_SCENE))).is_equal(60)


## The flow, in the tree, listens to every scene change, and applies the current scene's cap at its
## start (the gdUnit runner's scene keeps the cap).
func test_the_menu_flow_applies_the_cap_on_every_scene_change() -> void:
	Engine.max_fps = 42
	var flow: Node = auto_free((load(FLOW_SCRIPT) as GDScript).new())
	add_child(flow)
	assert_bool(get_tree().scene_changed.is_connected(flow._on_scene_changed)).is_true()
	assert_int(Engine.max_fps).is_equal(42)
	flow._on_scene_changed()
	assert_int(Engine.max_fps).is_equal(42)
	remove_child(flow)


## An instance of `path`, not in the tree (no _ready runs), freed with the case.
func _scene(path: String) -> Node:
	return auto_free((load(path) as PackedScene).instantiate())
