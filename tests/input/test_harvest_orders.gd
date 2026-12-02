extends GdUnitTestSuite
## Orders to tankers by gestures (plan P87, ADR 0019 section 3, rev 5: tankers, oil and gas) through
## the real TouchInput, GestureRecognizer and PlayerController in the main scene at the six screens
## (ScreenSizes.ALL), with a fake clock. With tankers alone selected a tap on an oil or gas field,
## or within a fingertip's reach of one (`hit_radius_dp`), sends HARVEST with the selected ids and
## the tapped point, and no MOVE, when the sim would take it: ore is left within the rules'
## `harvest_pick_milli` of the point (`Harvest._scan`'s own test). A tap anywhere else, on a dry
## field or past that reach, or with any other unit among the selection, moves as before. The
## field is `OrdersRig`'s: a 2 x 2 block of ore at tiles (16, 16) to (17, 17), whose lowest corner
## is the ground point (18000, 18000) at world px (0, 576).
## In a cross match (ADR 0061, P813 and P828) the tap asks for the tankers' own kind: a tap on the
## other side's field is a move.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Rig: GDScript = preload("res://tests/input/support/orders_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const FIELD_CELL: Vector2 = Vector2(0.0, 528.0)  ## The middle of tile (16, 16).
const FIELD_BOTTOM: Vector2 = Vector2(0.0, 576.0)  ## The block's lowest corner.
const TANKERS: Array[int] = [Rig.TANKER_A, Rig.TANKER_B]
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

var _window_size_before: Vector2i
var _rig: Rig = Rig.new()


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	_rig = Rig.new()
	var scene: Node2D = auto_free(MAIN_SCENE.instantiate())
	(scene.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()
	add_child(scene)
	await await_idle_frame()
	_rig.bind(scene)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_tap_on_a_field_with_tankers_selected_sends_one_harvest_and_no_move() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		var note: String = str(size)
		_select_tankers()
		for world: Vector2 in [FIELD_CELL, Rig.tile_px(17, 17), Rig.tile_px(16, 17)]:
			_rig.sent.clear()
			_rig.tap_world(world)
			assert_array(_rig.sent).override_failure_message(note).has_size(1)
			var command: Command = _rig.sent[0]
			assert_int(command.type).override_failure_message(note).is_equal(Command.Type.HARVEST)
			assert_int(command.player_id).is_equal(1)
			assert_array(command.unit_ids).override_failure_message(note).is_equal(TANKERS)
			_assert_near(Vector2i(command.target_x, command.target_y), world, note)
			assert_array(_rig.controller.selection.selected).is_equal(TANKERS)  # Ordering keeps them.
		assert_int(_rig.main.get_node("MarkerLayer").active_count()).is_greater(0)  # The chevrons.


func test_a_tap_on_a_field_with_one_tanker_selected_sends_harvest_for_it() -> void:
	await _show(ScreenSizes.PORTRAIT[0])
	_rig.tap_unit(Rig.TANKER_B)
	assert_array(_rig.controller.selection.selected).is_equal([Rig.TANKER_B])
	assert_array(_rig.sent).is_empty()
	_rig.tap_world(FIELD_CELL)
	assert_array(_rig.sent).has_size(1)
	assert_int(_rig.sent[0].type).is_equal(Command.Type.HARVEST)
	assert_array(_rig.sent[0].unit_ids).is_equal([Rig.TANKER_B])


func test_a_tap_on_the_ground_with_tankers_selected_moves_them() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		var note: String = str(size)
		_select_tankers()
		var world: Vector2 = Rig.tile_px(Rig.GROUND.x, Rig.GROUND.y)
		_rig.tap_world(world)
		assert_array(_rig.sent).override_failure_message(note).has_size(1)
		assert_int(_rig.sent[0].type).override_failure_message(note).is_equal(Command.Type.MOVE)
		assert_array(_rig.sent[0].unit_ids).override_failure_message(note).is_equal(TANKERS)
		_assert_near(Vector2i(_rig.sent[0].target_x, _rig.sent[0].target_y), world, note)


## The field's reach is a fingertip, 48 dp across like a unit's hit (`hit_radius_dp`, dp so the same
## on every phone): a tap half a radius below the block's lowest corner is on the field, one a
## little past the radius is not.
func test_a_tap_within_a_fingertip_of_the_field_harvests_and_one_past_it_moves() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		var note: String = str(size)
		var reach: float = UiScale.dp(_rig.controller.settings.hit_radius_dp)  # Zoom 1.
		_select_tankers()
		_rig.tap_world(FIELD_BOTTOM + Vector2(0.0, reach * 0.5))
		assert_array(_rig.sent).override_failure_message(note).has_size(1)
		assert_int(_rig.sent[0].type).override_failure_message(note).is_equal(Command.Type.HARVEST)
		_rig.sent.clear()
		_rig.tap_world(FIELD_BOTTOM + Vector2(0.0, reach + 6.0))
		assert_array(_rig.sent).override_failure_message(note).has_size(1)
		assert_int(_rig.sent[0].type).override_failure_message(note).is_equal(Command.Type.MOVE)


## The reach is in dp on the screen, so it shrinks in world px as the camera zooms in: a tap 0.85
## of it below the corner is on the field at zoom 1 and past it at zoom 1.5.
func test_the_reach_follows_the_zoom() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	var reach: float = UiScale.dp(_rig.controller.settings.hit_radius_dp)
	_rig.camera.zoom = Vector2.ONE * 1.5
	_select_tankers()
	_rig.tap_world(FIELD_BOTTOM + Vector2(0.0, reach / 1.5 * 0.5))
	assert_int(_rig.sent[0].type).is_equal(Command.Type.HARVEST)
	_rig.sent.clear()
	_rig.tap_world(FIELD_BOTTOM + Vector2(0.0, reach * 0.85))
	assert_int(_rig.sent[0].type).is_equal(Command.Type.MOVE)
	_rig.sent.clear()
	_rig.camera.zoom = Vector2.ONE
	_rig.tap_world(FIELD_BOTTOM + Vector2(0.0, reach * 0.85))
	assert_int(_rig.sent[0].type).is_equal(Command.Type.HARVEST)


func test_with_other_units_among_the_selection_a_tap_on_a_field_moves_them_all() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		var note: String = str(size)
		_rig.controller.selection.set_ids(PackedInt32Array([Rig.TANKER_A, Rig.TANK]))
		_rig.tap_world(FIELD_CELL)
		assert_array(_rig.sent).override_failure_message(note).has_size(1)
		assert_int(_rig.sent[0].type).override_failure_message(note).is_equal(Command.Type.MOVE)
		assert_array(_rig.sent[0].unit_ids).is_equal([Rig.TANKER_A, Rig.TANK])


func test_combat_units_selected_move_to_a_field_and_do_not_harvest() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		var note: String = str(size)
		_rig.controller.selection.set_ids(PackedInt32Array([Rig.TANK, Rig.RIFLE]))
		_rig.tap_world(FIELD_CELL)
		assert_array(_rig.sent).override_failure_message(note).has_size(1)
		assert_int(_rig.sent[0].type).override_failure_message(note).is_equal(Command.Type.MOVE)


## The whole way through the sim: a tanker the player moved away stands idle; the tap on the field
## sends HARVEST, and the next tick has it seeking an ore cell of the field.
@warning_ignore("integer_division")
func test_the_sim_takes_the_harvest_and_the_tanker_seeks_the_field() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_rig.send_to_the_sim()
	_rig.controller.selection.set_ids(PackedInt32Array([Rig.TANKER_A]))
	_rig.tap_world(Rig.tile_px(Rig.GROUND.x, Rig.GROUND.y))  # A MOVE hands it to the player.
	_rig.runner.run_ticks(2)
	var snap: MatchSnapshot = _rig.runner.snapshot
	var row: int = snap.index_of(Rig.TANKER_A)
	assert_int(snap.harvest_mode[row]).is_equal(World.HarvestMode.IDLE)
	_rig.tap_world(FIELD_CELL)
	_rig.runner.run_ticks(2)
	snap = _rig.runner.snapshot
	assert_int(snap.harvest_mode[row]).is_equal(World.HarvestMode.SEEK)
	assert_bool(snap.harvest_slot[row] >= 0).is_true()
	var cell: int = snap.ore_cell[snap.harvest_slot[row]]
	var tile: Vector2i = Vector2i(cell % snap.map_cols, cell / snap.map_cols)
	assert_bool(Rig.FIELD_TILES.has(tile)).override_failure_message(str(tile)).is_true()


## A 6-inch phone (1.75 base px per dp) at zoom 0.75: the fingertip's 24 dp reach is 56 world px,
## which on the ground is more than `harvest_pick_milli` from the ore. A tap at the fringe of the
## reach is on the field to the view but out of the sim's reach, and moves; one inside harvests, and
## the tanker is seeking it. Through the sim, the tanker having been handed to the player first.
func test_on_a_phone_at_zoom_three_quarters_a_tap_at_the_fringe_moves_and_one_inside_harvests(
) -> void:
	await _phone()
	_rig.send_to_the_sim()
	var pick: int = _rig.runner.scenario.rules.harvest_pick_milli
	var reach: float = UiScale.dp(_rig.controller.settings.hit_radius_dp) / 0.75
	var fringe: Vector2 = FIELD_BOTTOM + Vector2(0.0, reach - 1.0)
	var inside: Vector2 = FIELD_BOTTOM + Vector2(0.0, 20.0)
	var snap: MatchSnapshot = _rig.runner.snapshot
	# What the case stands on: the fringe is on the field for the view and past the sim's reach.
	assert_bool(OrderRules.near_field(snap, fringe, reach)).is_true()
	assert_int(_nearest_ore_milli(fringe)).is_greater(pick)
	assert_int(_nearest_ore_milli(inside)).is_less(pick)
	_rig.controller.selection.set_ids(PackedInt32Array([Rig.TANKER_A]))
	_rig.tap_world(Rig.tile_px(Rig.GROUND.x, Rig.GROUND.y))  # A MOVE hands it to the player.
	_rig.runner.run_ticks(2)
	var row: int = snap.index_of(Rig.TANKER_A)
	assert_int(_rig.runner.snapshot.harvest_mode[row]).is_equal(World.HarvestMode.IDLE)
	_rig.sent.clear()
	_rig.tap_world(fringe)
	assert_array(_rig.sent).has_size(1)
	assert_int(_rig.sent[0].type).is_equal(Command.Type.MOVE)
	_rig.runner.run_ticks(2)
	assert_int(_rig.runner.snapshot.harvest_mode[row]).is_equal(World.HarvestMode.IDLE)
	_rig.sent.clear()
	_rig.tap_world(inside)
	assert_array(_rig.sent).has_size(1)
	assert_int(_rig.sent[0].type).is_equal(Command.Type.HARVEST)
	_rig.runner.run_ticks(2)
	assert_int(_rig.runner.snapshot.harvest_mode[row]).is_equal(World.HarvestMode.SEEK)
	assert_bool(_rig.runner.snapshot.harvest_slot[row] >= 0).is_true()


## A field with no ore left is a tap on the ground; one with a dry cell and ore in the others still
## harvests, as the sim takes the ore nearest the point.
func test_a_dry_field_is_a_move_and_a_dry_cell_in_a_field_with_ore_left_still_harvests() -> void:
	await _show(ScreenSizes.LANDSCAPE[1])
	_rig.send_to_the_sim()
	_rig.controller.selection.set_ids(PackedInt32Array([Rig.TANKER_A]))
	_rig.tap_world(Rig.tile_px(Rig.GROUND.x, Rig.GROUND.y))  # A MOVE hands it to the player.
	_rig.runner.run_ticks(2)  # Tick 0 is a regrowth tick: the ore is emptied after it.
	_rig.runner.world.ore_amount.fill(0)
	_rig.runner.run_ticks(1)
	var snap: MatchSnapshot = _rig.runner.snapshot
	var row: int = snap.index_of(Rig.TANKER_A)
	assert_int(Array(snap.ore_amount).max()).is_equal(0)  # The whole field is dry.
	assert_int(snap.harvest_mode[row]).is_equal(World.HarvestMode.IDLE)
	_rig.sent.clear()
	_rig.tap_world(FIELD_CELL)
	assert_array(_rig.sent).has_size(1)
	assert_int(_rig.sent[0].type).is_equal(Command.Type.MOVE)
	_rig.runner.run_ticks(2)
	assert_int(_rig.runner.snapshot.harvest_mode[row]).is_equal(World.HarvestMode.IDLE)
	# Ore in every cell but the one under the finger.
	_rig.runner.world.ore_amount.fill(50)
	_rig.runner.world.ore_amount[0] = 0
	_rig.runner.run_ticks(1)
	assert_int(_rig.runner.snapshot.ore_amount[0]).is_equal(0)
	_rig.sent.clear()
	_rig.tap_world(FIELD_CELL)  # The dry cell's own middle.
	assert_array(_rig.sent).has_size(1)
	assert_int(_rig.sent[0].type).is_equal(Command.Type.HARVEST)
	_rig.runner.run_ticks(2)
	assert_int(_rig.runner.snapshot.harvest_mode[row]).is_equal(World.HarvestMode.SEEK)
	assert_bool(_rig.runner.snapshot.harvest_slot[row] > 0).is_true()  # Another cell of the field.


## A size, with the camera back at zoom 1, nothing selected and nothing recorded.
func _show(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	_rig.reset()


## The rig's scenario as a cross match: Ironward for player 1 and Facet for player 2, whose
## Headquarters stands at `enemy_hq`.
func _cross(enemy_hq: Vector2i) -> ScenarioDef:
	var scenario: ScenarioDef = Rig.scenario()
	var factions: Array[FactionDef] = [
		null,
		load("res://data/factions/fossil.tres") as FactionDef,
		load("res://data/factions/renew.tres") as FactionDef
	]
	scenario.factions = factions
	for spawn: SpawnDef in scenario.spawns:
		if spawn.owner == 2 and spawn.origin_tile == Vector2i(24, 24):
			spawn.origin_tile = enemy_hq
	return scenario


## Puts the main scene of `before_test` away and starts one on `scenario`, bound to a fresh rig.
func _rebuild(scenario: ScenarioDef) -> void:
	_rig.main.queue_free()
	await await_idle_frame()
	CommandQueue.clear()
	_rig = Rig.new()
	var scene: Node2D = auto_free(MAIN_SCENE.instantiate())
	(scene.get_node("MatchRunner") as MatchRunner).scenario = scenario
	add_child(scene)
	await await_idle_frame()
	_rig.bind(scene)


func _select_tankers() -> void:
	_rig.controller.selection.set_ids(PackedInt32Array(TANKERS))


## `got` (milli-tiles) is the tapped world point `world` put back on the ground, within 2 milli.
func _assert_near(got: Vector2i, world: Vector2, note: String) -> void:
	var want: Vector2i = IsoProjection.px_to_ground(world)
	assert_int(absi(got.x - want.x)).override_failure_message(note).is_less_equal(2)
	assert_int(absi(got.y - want.y)).override_failure_message(note).is_less_equal(2)


## The 6-inch phone profile (read from `UiProfiles`, not spelt out here) at its window size, the
## camera at zoom 0.75, nothing selected and nothing recorded.
func _phone() -> void:
	var android: UiMetrics = UiProfiles.by_name(&"android_6in")
	UiScale.set_override(android)
	get_window().size = android.window_size
	await await_idle_frame()
	_rig.reset()
	_rig.camera.zoom = Vector2.ONE * 0.75


## The distance in milli-tiles from the ground point under the world px `world` to the centre of
## the nearest ore cell, whatever it holds.
@warning_ignore("integer_division")
func _nearest_ore_milli(world: Vector2) -> int:
	var snap: MatchSnapshot = _rig.runner.snapshot
	var at: Vector2i = IsoProjection.px_to_ground(world)
	var best: float = INF
	for cell: int in snap.ore_cell:
		var dx: int = cell % snap.map_cols * World.MILLI_PER_TILE + World.TILE_CENTRE - at.x
		var dy: int = cell / snap.map_cols * World.MILLI_PER_TILE + World.TILE_CENTRE - at.y
		best = minf(best, sqrt(float(dx * dx + dy * dy)))
	return roundi(best)


## P813 (ADR 0061 section 5): in a mixed match the tap asks for cells of the selected tankers' own
## kind. The rig's field made all LITHIUM in the published snapshot (the runner is paused, so it
## stays): the FOSSIL tankers move there, and the same tankers of the LITHIUM kind harvest it.
@warning_ignore("integer_division")
func test_in_a_mixed_match_a_tap_harvests_only_a_field_of_the_tankers_kind() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	var snap: MatchSnapshot = _rig.runner.snapshot
	var tanker_type: int = snap.type_index[snap.index_of(Rig.TANKER_A)]
	snap.ore_mixed = 1
	snap.ore_kind = PackedByteArray()
	for _cell: int in snap.ore_cell:
		snap.ore_kind.append(World.HarvestKind.LITHIUM)
	snap.type_harvest_kind[tanker_type] = World.HarvestKind.FOSSIL
	_select_tankers()
	_rig.tap_world(FIELD_CELL)  # No FOSSIL cell at all: both checks say no (each has its own suite).
	assert_array(_rig.sent).has_size(1)
	assert_int((_rig.sent[0] as Command).type).is_equal(Command.Type.MOVE)
	snap.type_harvest_kind[tanker_type] = World.HarvestKind.LITHIUM
	_rig.sent.clear()
	_rig.tap_world(FIELD_CELL)
	assert_array(_rig.sent).has_size(1)
	assert_int((_rig.sent[0] as Command).type).is_equal(Command.Type.HARVEST)
	snap.ore_mixed = 0  # One kind in the match: every cell is every tanker's.
	snap.type_harvest_kind[tanker_type] = World.HarvestKind.FOSSIL
	_rig.sent.clear()
	_rig.tap_world(FIELD_CELL)
	assert_array(_rig.sent).has_size(1)
	assert_int((_rig.sent[0] as Command).type).is_equal(Command.Type.HARVEST)
	# A hand-made split (a shipped field is one kind since P825; this pins the filter): the cells up
	# to column 16 FOSSIL and dry, the rest LITHIUM with ore. The tap is on the FOSSIL tankers' own
	# cells (near_field, where dry cells count), but none of their kind has ore within reach
	# (ore_within), though LITHIUM beside it does: without the kind filter this would be a HARVEST.
	snap.ore_mixed = 1
	for index: int in snap.ore_cell.size():
		var col: int = snap.ore_cell[index] % snap.map_cols
		snap.ore_kind[index] = World.HarvestKind.FOSSIL if col <= 16 else World.HarvestKind.LITHIUM
		if snap.ore_kind[index] == World.HarvestKind.FOSSIL:
			snap.ore_amount[index] = 0
	_rig.sent.clear()
	_rig.tap_world(FIELD_CELL)  # Tile (16, 16): FOSSIL, dry.
	assert_array(_rig.sent).has_size(1)
	assert_int((_rig.sent[0] as Command).type).is_equal(Command.Type.MOVE)


## P828 (ADR 0061 sections 2 and 5, as amended 2026-12-01): a cross match loaded the real way,
## the rig's factions set to Ironward (player 1) and Facet (player 2). `WorldLoad` gives the field
## to the nearer base: Facet's Headquarters at (24, 24) is nearer, so the field is brine, the other
## side's, and a tap on it with only the Ironward tankers selected is a move. With Facet's
## Headquarters moved to (29, 29), Ironward's is nearer: the field is oil and the same tap harvests.
func test_in_a_cross_match_a_tap_on_the_other_sides_field_with_only_tankers_is_a_move() -> void:
	for entry: Array in [
		[Vector2i(24, 24), Command.Type.MOVE], [Vector2i(29, 29), Command.Type.HARVEST]
	]:
		await _rebuild(_cross(entry[0]))
		await _show(ScreenSizes.LANDSCAPE[0])
		var snap: MatchSnapshot = _rig.runner.snapshot
		var note: String = "Facet's Headquarters at %s" % entry[0]
		assert_int(snap.ore_mixed).override_failure_message(note).is_equal(1)
		var tanker_type: int = snap.type_index[snap.index_of(Rig.TANKER_A)]
		var own: int = snap.type_harvest_kind[tanker_type]
		assert_int(own).is_equal(World.HarvestKind.FOSSIL)
		var want: int = World.HarvestKind.LITHIUM if entry[1] == Command.Type.MOVE else own
		for kind: int in snap.ore_kind:
			assert_int(kind).override_failure_message(note).is_equal(want)
		_select_tankers()
		_rig.tap_world(FIELD_CELL)
		assert_array(_rig.sent).override_failure_message(note).has_size(1)
		assert_int((_rig.sent[0] as Command).type).override_failure_message(note).is_equal(entry[1])


## P813 (ADR 0061 section 5): the kinds narrow only `ore_within`; the field is every kind's. Zoomed
## in, the fingertip's reach is a few world px, so the middle of a LITHIUM cell is outside every
## FOSSIL cell's grown diamond, yet FOSSIL ore lies a tile away, within `harvest_pick_milli`: the
## FOSSIL tankers harvest, as the sim would take them to that ore.
func test_zoomed_in_a_tap_on_another_kinds_cell_beside_own_ore_harvests() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	var snap: MatchSnapshot = _rig.runner.snapshot
	var tanker_type: int = snap.type_index[snap.index_of(Rig.TANKER_A)]
	snap.ore_mixed = 1
	snap.ore_kind = PackedByteArray()
	var tapped: int = 16 * snap.map_cols + 16  # Tile (16, 16), under FIELD_CELL.
	for cell: int in snap.ore_cell:
		var lithium: bool = cell == tapped
		snap.ore_kind.append(World.HarvestKind.LITHIUM if lithium else World.HarvestKind.FOSSIL)
	snap.type_harvest_kind[tanker_type] = World.HarvestKind.FOSSIL
	_rig.camera.zoom = Vector2.ONE * 4.0
	var settings: InputSettings = _rig.controller.settings
	var reach: float = UiScale.dp(settings.hit_radius_dp) / _rig.camera.zoom.x
	# The side neighbour's diamond, grown by `reach`, misses the middle of the tapped cell.
	var across: float = IsoProjection.HALF_W + reach
	var down: float = IsoProjection.HALF_H + reach
	assert_float(IsoProjection.HALF_W / across + IsoProjection.HALF_H / down).is_greater(1.0)
	_select_tankers()
	_rig.tap_world(FIELD_CELL)
	_rig.camera.zoom = Vector2.ONE
	assert_array(_rig.sent).has_size(1)
	assert_int((_rig.sent[0] as Command).type).is_equal(Command.Type.HARVEST)
