extends GdUnitTestSuite
## The "BUILD FIRST" plate on the refinery's card (row 239): on the faction's refinery until the
## local player owns one (a site counts), on its requirement's card while that is missing, never on
## another card, never over a part of the card that
## must stay readable (TUT1), in both card sizes at the six phone sizes of ADR 0015.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Sw: GDScript = preload("res://tests/ui/support/sidebar_world.gd")
const FOSSIL: int = 0
const RENEW: int = 1
const BASE: Array[String] = ["headquarters", "power_plant", "barracks", "vehicle_factory"]

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _sidebar: BuildSidebar
var _root: Control


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func after_test() -> void:
	FirstRefinery.paused = false
	MenuRig.end()
	UiScale.clear_override()
	HudLayout.bottom_zone_dp = 0.0
	if is_instance_valid(_root):
		_root.get_parent().remove_child(_root)
		_root.free()


func before_test() -> void:
	MenuRig.begin()


func test_the_plate_is_on_the_refinery_until_one_is_owned_site_or_finished() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	Sw.own(world, BASE)
	_publish(world)
	assert_bool(_shows("refinery")).is_true()
	assert_str(_plate("refinery").text).is_equal(FirstRefinery.WORD)
	var refinery: int = world.index_of(Sw.own(world, ["refinery"], 1)[0])
	world.build_left[refinery] = 500  # A construction site counts as owned.
	_publish(world)
	assert_bool(_shows("refinery")).is_false()
	world.build_left[refinery] = 0
	_publish(world)
	assert_bool(_shows("refinery")).is_false()
	world = _world(FOSSIL)  # Lost: no refinery row any more, the plate is back.
	Sw.own(world, BASE)
	_publish(world)
	assert_bool(_shows("refinery")).is_true()


func test_the_plate_is_on_no_other_card() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	Sw.own(world, BASE)
	_publish(world)
	for id: String in ["power_plant", "barracks", "vehicle_factory", "defence_turret"]:
		assert_bool(_shows(id)).override_failure_message(id).is_false()
	for tab: int in [World.Tab.INFANTRY, World.Tab.VEHICLES]:
		_sidebar.select_tab(tab)
		for tile: Node in _sidebar.find_children("Tile_*", "ItemTile", true, false):
			var card: ItemTile = tile as ItemTile
			if card.tab == tab:
				assert_bool(card.find_child("First", true, false).visible).is_false()


func test_the_other_factions_refinery_gets_the_plate_by_role_not_by_name() -> void:
	await _open()
	var world: World = _world(RENEW)
	Sw.own(world, BASE)
	_publish(world)
	assert_bool(_shows("refinery")).is_true()
	assert_bool(_shows("power_plant")).is_false()


func test_a_refinery_in_the_queue_hides_the_plate_so_the_fill_and_the_count_stay_clear() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	Sw.own(world, BASE)
	Sw.enqueue(world, World.Tab.STRUCTURES, ["refinery"], 100)
	_publish(world)
	assert_int(_tile("refinery").queued).is_equal(1)
	assert_bool(_shows("refinery")).is_false()


func test_a_locked_refinery_shows_no_plate() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	Sw.own(world, ["barracks"])  # No headquarters: the refinery's requirement is missing.
	_publish(world)
	assert_int(_tile("refinery").state).is_equal(ItemTile.State.LOCKED)
	assert_bool(_shows("refinery")).is_false()


## Option a (the lead, 2026-12-16): while the refinery's card is LOCKED by its requirement, the
## plate is on that requirement's card, one hop through `type_requires` (the shipped Oil Works and
## Salt Hall need the power plant); a placed requirement takes it off there, and once it stands the
## plate moves to the refinery.
func test_the_plate_follows_the_chain_to_the_refinerys_requirement() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	world.type_requires[Sw.type_of(world, "refinery")] = Sw.type_of(world, "power_plant")
	Sw.own(world, ["headquarters", "barracks", "vehicle_factory"])
	_publish(world)
	assert_int(_tile("refinery").state).is_equal(ItemTile.State.LOCKED)
	assert_bool(_shows("refinery")).is_false()
	assert_bool(_shows("power_plant")).is_true()
	for id: String in ["barracks", "vehicle_factory", "defence_turret"]:
		assert_bool(_shows(id)).override_failure_message(id).is_false()
	var plant: int = world.index_of(Sw.own(world, ["power_plant"], 1)[0])
	world.build_left[plant] = 500  # Placed, still a site: the step is taken, the refinery waits.
	_publish(world)
	assert_bool(_shows("power_plant")).is_false()
	assert_bool(_shows("refinery")).is_false()
	world.build_left[plant] = 0
	_publish(world)
	assert_bool(_shows("power_plant")).is_false()
	assert_bool(_shows("refinery")).is_true()


## The lead's lens 2 (row 239): a lesson leads with its own steps, so no card carries the plate
## while one runs (`TutorialHost` pauses the hint on `begin` and clears it when it leaves).
func test_no_plate_while_a_lesson_runs() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	world.type_requires[Sw.type_of(world, "refinery")] = Sw.type_of(world, "power_plant")
	Sw.own(world, ["headquarters", "barracks", "vehicle_factory"])
	FirstRefinery.paused = true
	_publish(world)
	for id: String in ["refinery", "power_plant", "barracks"]:
		assert_bool(_shows(id)).override_failure_message(id).is_false()
	FirstRefinery.paused = false
	_publish(world, 1)
	assert_bool(_shows("power_plant")).is_true()


## A mission that closes the refinery to the player (`mission_allowed` 0) shows the plate nowhere,
## not on the refinery's requirement either; one that starts with a refinery shows none (owned).
func test_a_mission_with_no_refinery_shows_no_plate() -> void:
	await _open()
	var world: World = _world(FOSSIL)
	var types: int = world.type_tab.size()
	var refinery: int = Sw.type_of(world, "refinery")
	world.type_requires[refinery] = Sw.type_of(world, "power_plant")
	world.mission_allowed.resize(3 * types)
	world.mission_allowed.fill(1)
	world.mission_allowed[1 * types + refinery] = 0
	Sw.own(world, ["headquarters", "barracks", "vehicle_factory"])
	_publish(world)
	for id: String in ["power_plant", "barracks", "vehicle_factory"]:
		assert_bool(_shows(id)).override_failure_message(id).is_false()


func test_the_plate_clears_every_readable_part_of_the_card_in_every_state_and_size() -> void:
	var states: Array = [
		[ItemTile.State.AVAILABLE, 0, 0.0],
		[ItemTile.State.UNAFFORDABLE, 0, 0.0],
		[ItemTile.State.FULL, 0, 0.0],
	]
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for key: StringName in profiles:
			for card: Vector2 in [ItemTile.CARD_DP, ItemTile.CARD_PORTRAIT_DP]:
				for at: Array in states:
					await _check_card(key, profiles[key], card, at)


func _check_card(key: StringName, profile: UiMetrics, card: Vector2, at: Array) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var tile: ItemTile = ItemTile.new()
	tile.setup(0, 0, null, 1400, "Oil Works")
	tile.set_card(card)
	_root.add_child(tile)
	tile.show_state(at[0], at[1], at[2])
	tile.set_first(true)
	tile.size = card * UiScale.base_px_per_dp()
	await await_idle_frame()
	await await_idle_frame()
	var plate: Control = tile.find_child("First", true, false)
	var label: String = "%s %s %s" % [key, card, at]
	assert_bool(plate.visible).override_failure_message(label).is_true()
	var rect: Rect2 = plate.get_global_rect()
	assert_bool(tile.get_global_rect().encloses(rect)).override_failure_message(label).is_true()
	var words: Array[Rect2] = []
	tile.readable_rects(words)
	for word: Rect2 in words:
		(
			assert_bool(rect.intersects(word, false))
			. override_failure_message("%s: plate %s over %s" % [label, rect, word])
			. is_false()
		)
	_root.get_parent().remove_child(_root)
	_root.free()


## A world of the shipped tables with the two factions set: the refinery and the headquarters are
## `faction`'s, the rest left as the table has them.
func _world(faction: int) -> World:
	var world: World = Sw.world()
	world.faction_ids = [&"fossil", &"renew"]
	for id: String in ["headquarters", "refinery", "power_plant", "barracks", "vehicle_factory"]:
		world.type_faction[Sw.type_of(world, id)] = faction
	world.type_faction[Sw.type_of(world, "defence_turret")] = faction
	return world


func _tile(id: String) -> ItemTile:
	return _sidebar.find_child("Tile_" + id, true, false) as ItemTile


func _plate(id: String) -> Label:
	return _tile(id).find_child("First", true, false) as Label


func _shows(id: String) -> bool:
	return _plate(id).visible


func _publish(world: World, serial: int = 0) -> void:
	_runner.snapshot = Sw.snapshot(world, serial)
	_sidebar.refresh()


func _open() -> void:
	var metrics: UiMetrics = UiProfiles.by_name(&"android_6in")
	UiScale.set_override(metrics)
	get_window().size = metrics.window_size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	_main.get_node("MatchRunner").paused = true
	add_child(_main)
	await await_idle_frame()
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _main.get_node("MatchRunner").scenario
	_sidebar = _main.get_node("Hud").find_child("BuildSidebar", true, false)
	_sidebar.open()
	await await_idle_frame()
	_sidebar.runner = _runner
