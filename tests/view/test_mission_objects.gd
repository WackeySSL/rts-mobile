extends GdUnitTestSuite
## The mechanics on the map (plan row P727a, ADR 0056 section 14): MissionObjects on the P701 rig
## plus player 2's lockup (id 8, group `hold`) holding two rifle squads of player 1 for the site
## `cells` (extraction area `home`, tile 0, 0), an item `box` (a recorder) at tile (5, 8), a PLANT
## on the power plant (id 7, group `target`), a BONUS UNSEEN on `force` watched by player 2 and a
## route `patrol` for `guards` (player 2's tanks 4 to 6) and a route `escort` for player 1's LOCKED
## `convoy` (one tank), both through tiles (2, 2), (6, 2) and (6, 6). Driven through `refresh` on
## snapshots whose mechanics are set by hand; the fog is set by hand too. Layers: GROUND 0,
## OVERHEAD 1, SHOWN 2.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const LOCKUP_ID: int = 8
const PLANT_ID: int = 7
const PLANT: int = 5  ## The objective indexes the fixture appends.
const UNSEEN: int = 6
const GROUND: int = MissionObjects.GROUND
const OVERHEAD: int = MissionObjects.OVERHEAD
const SHOWN: int = MissionObjects.SHOWN

var _runner: MatchRunner
var _objects: MissionObjects


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _scenario()
	_objects = auto_free(MissionObjects.new())
	_objects.runner = _runner


func _scenario() -> ScenarioDef:
	var scenario: ScenarioDef = Rig.scenario()
	var lockup: BuildingDef = BuildingDef.new()
	lockup.type_id = &"test_lockup"
	lockup.max_hp = 1000
	lockup.armour = World.Armour.BUILDING
	lockup.footprint = Vector2i(2, 2)
	lockup.carry_slots = 2
	var hold: SpawnDef = Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(13, 1), &"hold")
	hold.unit = lockup
	scenario.spawns.append(hold)
	scenario.spawns.append(Rig.spawn(1, Rig.TANK, 1, Vector2i(3, 12), &"convoy"))
	var mission: MissionRulesDef = scenario.mission
	(
		mission
		. groups
		. append_array(
			[
				Rig.group(&"hold", 2, 0),
				Rig.group(&"crew", 1, 0),
				Rig.group(&"convoy", 1, MissionGroupDef.Flag.LOCKED),
			]
		)
	)
	var site: MissionCaptiveDef = MissionCaptiveDef.new()
	site.id = &"cells"
	site.unit_type = &"rifle_squad"
	site.count = 2
	site.holding_group = &"hold"
	site.release = 0
	site.muster_tile = Vector2i(4, 4)
	site.extraction = &"home"
	site.group = &"crew"
	mission.captives = [site]
	var item: MissionItemDef = MissionItemDef.new()
	item.id = &"box"
	item.look = &"recorder"
	item.cell = Vector2i(5, 8)
	item.delivery = &"home"
	mission.items = [item]
	var plant: MissionObjectiveDef = Rig.objective(&"charge", MissionObjectiveDef.Kind.PLANT)
	plant.group = &"target"
	plant.unit_type = &"rifle_squad"
	plant.reach = 500
	plant.ticks = 12
	plant.amount = 100
	plant.count = 1
	var quiet: MissionObjectiveDef = Rig.objective(&"quiet", MissionObjectiveDef.Kind.UNSEEN)
	quiet.role = MissionObjectiveDef.Role.BONUS
	quiet.group = &"force"
	quiet.watcher = 2
	mission.objectives.append_array([plant, quiet])
	var patrol: MissionRouteDef = MissionRouteDef.new()
	patrol.id = &"patrol"
	patrol.group = &"guards"
	patrol.tiles = [Vector2i(2, 2), Vector2i(6, 2), Vector2i(6, 6)]
	var escort: MissionRouteDef = MissionRouteDef.new()
	escort.id = &"escort"
	escort.group = &"convoy"
	escort.tiles = patrol.tiles.duplicate()
	mission.routes = [patrol, escort]
	return scenario


## A snapshot of the rig with every objective but `collect` settled, an unfound item and nobody
## seeing anything; `tick` its tick.
func _snapshot(tick: int = 0) -> MatchSnapshot:
	assert_array(MissionRules.problems(_runner.scenario)).is_empty()
	var world: World = World.from_scenario(
		_runner.scenario, DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	snap.tick = tick
	snap.fog.visible.fill(0)
	snap.ghost_count.fill(0)
	snap.mission_obj_state[UNSEEN] = MissionObjectiveDef.State.DONE
	return snap


func _show(snap: MatchSnapshot) -> void:
	_runner.snapshot = snap
	_objects.refresh()


func _textures(layer: int) -> Array:
	var out: Array = []
	for index: int in _objects.mark_count(layer):
		out.append(_objects.mark_texture(layer, index).resource_path.get_file())
	return out


## Player 1 sees the cell of milli-tile point (x, y).
func _see(snap: MatchSnapshot, x: int, y: int) -> void:
	snap.fog.visible[snap.cell_of(x, y)] = 1


## The flare stands in `home` while a captive is left: its ground mark (over the shroud) and a
## smoke frame (by tick); it goes out when none is left.
func test_the_flare_stands_while_a_captive_is_left() -> void:
	var snap: MatchSnapshot = _snapshot(5)
	assert_int(snap.mission_site_left[0]).is_equal(2)
	_show(snap)
	assert_array(_textures(SHOWN)).is_equal(["flare_mark.svg"])
	assert_array(_textures(OVERHEAD)).is_equal(["flare_smoke_f1.svg"])  # Tick 5: frame 5 / 4 = 1.
	var mark: Rect2 = _objects.mark_rect(SHOWN, 0)
	assert_vector(mark.get_center()).is_equal_approx(
		IsoProjection.ground_to_px(500, 500), Vector2(0.01, 0.01)
	)
	snap = _snapshot(6)
	snap.mission_site_left[0] = 0
	_show(snap)
	assert_array([_objects.mark_count(SHOWN), _objects.mark_count(OVERHEAD)]).is_equal([0, 0])


## The capture counts a site's captives left: EXTRACTED ones and dead ones do not count, so the
## flare goes out once every captive is out or dead (a dead member keeps its LIVE state).
func test_dead_and_extracted_captives_are_not_left() -> void:
	var world: World = World.from_scenario(
		_runner.scenario, DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	var crew: int = world.mission_sites[MissionLoad.Site.GROUP]
	var first: int = world.mission_groups[crew * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST]
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	assert_int(snap.mission_site_left[0]).is_equal(2)
	world.mission_member_state[first] = MissionGroupDef.MemberState.EXTRACTED
	# The second one dies aboard the lockup (its passenger record goes), still LIVE in its state.
	var id: int = world.mission_member_id[first + 1]
	assert_int(world.index_of(id)).is_equal(-1)  # Held aboard: a record, not a row.
	for record: int in world.pass_count:
		if world.pass_id[record] == id:
			world.pass_id[record] = -1
	snap.capture(world, null)
	assert_int(snap.mission_site_left[0]).is_equal(0)
	assert_int(MissionObjects.flare_points(snap).size()).is_equal(0)


## The captive sign: none while the snapshot names no holding building; over the lockup when it is
## named and seen; at its last-seen record's point when named but not seen; none once freed.
func test_the_captive_sign_follows_the_fog() -> void:
	var snap: MatchSnapshot = _snapshot()
	_show(snap)
	assert_bool(_textures(1).has("captive_sign.svg")).is_false()
	snap = _snapshot(1)
	snap.mission_site_holding[0] = LOCKUP_ID
	var row: int = snap.index_of(LOCKUP_ID)
	_see(snap, snap.pos_x[row], snap.pos_y[row])
	_show(snap)
	var at: int = _textures(1).find("captive_sign.svg")
	assert_int(at).is_greater_equal(0)
	var tip: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
	var rect: Rect2 = _objects.mark_rect(1, at)
	var anchor: Vector2 = MissionObjects.SIGN_ANCHOR * 0.5
	assert_vector(rect.position + anchor).is_equal_approx(
		tip - Vector2(0, MissionObjects.LIFT_SIGN), Vector2(0.01, 0.01)
	)
	snap = _snapshot(2)
	snap.mission_site_holding[0] = LOCKUP_ID
	var cap: int = snap.ghost_id.size() / snap.ghost_count.size()
	snap.ghost_id[cap] = LOCKUP_ID
	snap.ghost_cell[cap] = 3 * snap.map_cols + 12
	snap.ghost_count[1] = 1
	_show(snap)
	at = _textures(1).find("captive_sign.svg")
	rect = _objects.mark_rect(1, at)
	assert_vector(rect.position + anchor).is_equal_approx(
		IsoProjection.ground_to_px(12000, 3000) - Vector2(0, MissionObjects.LIFT_SIGN),
		Vector2(0.01, 0.01)
	)  # A 2x2 footprint's centre is its cell's corner, where GhostMemoryLayer draws the ghost.
	snap = _snapshot(3)
	snap.mission_site_holding[0] = LOCKUP_ID
	_see(snap, snap.pos_x[row], snap.pos_y[row])
	snap.mission_site_freed[0] = 2
	_show(snap)
	assert_bool(_textures(OVERHEAD).has("captive_sign.svg")).is_false()  # Freed: no sign.


## An item: nothing while unfound (masked); its look lying at its place once found; the carried
## icon over its holder; nothing once delivered.
func test_an_item_shows_only_once_found() -> void:
	var snap: MatchSnapshot = _snapshot()
	_show(snap)
	assert_bool(_textures(0).has("recorder.svg")).is_false()
	snap = _snapshot(1)
	snap.mission_item_state[0] = MissionItemDef.State.LYING
	snap.mission_item_x[0] = 5500
	snap.mission_item_y[0] = 8500
	_show(snap)
	var at: int = _textures(0).find("recorder.svg")
	assert_vector(_objects.mark_rect(0, at).get_center()).is_equal_approx(
		IsoProjection.ground_to_px(5500, 8500), Vector2(0.01, 0.01)
	)
	snap = _snapshot(2)
	snap.mission_item_state[0] = MissionItemDef.State.CARRIED
	snap.mission_item_holder[0] = 2
	var holder: int = snap.index_of(2)
	snap.prev_pos_x[holder] = snap.pos_x[holder] - 1000  # It walked a tile east this tick.
	_show(snap)
	assert_bool(_textures(0).has("recorder.svg")).is_false()
	at = _textures(OVERHEAD).find("carried.svg")
	assert_int(at).is_greater_equal(0)
	# Drawn at the blend: half way between its last and its new ground point.
	_runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK / 2
	var half: Vector2 = IsoProjection.ground_to_px(snap.pos_x[holder] - 500, snap.pos_y[holder])
	var offset: Vector2 = (
		MissionObjects.CARRIED_ANCHOR * 0.5 + Vector2(0, MissionObjects.LIFT_CARRIED)
	)
	assert_vector(_objects.mark_rect(OVERHEAD, at).position).is_equal_approx(
		half - offset, Vector2(0.01, 0.01)
	)
	_runner._micro_ticks = 0
	snap = _snapshot(3)
	snap.mission_item_state[0] = MissionItemDef.State.DELIVERED
	_show(snap)
	assert_bool(_textures(1).has("carried.svg")).is_false()


## A charge ring round a seen target part way: step count * 8 / ticks (ticks 12); none at 0, at
## the end or when the target is not seen. A CLAIM ring reads the claim counts the same way.
func test_the_charge_ring_fills_in_steps_on_a_seen_target() -> void:
	for case: Array in [
		[3, true, "ring_charge_2.svg"],
		[11, true, "ring_charge_7.svg"],
		[0, true, ""],
		[12, true, ""],
		[3, false, ""],
	]:
		var snap: MatchSnapshot = _snapshot(case[0] + 20 * int(case[1]))
		snap.mission_plant_progress[PLANT * Mission.PLANT_TARGETS] = case[0]
		if case[1]:
			var row: int = snap.index_of(PLANT_ID)
			_see(snap, snap.pos_x[row], snap.pos_y[row])
		_show(snap)
		assert_array(_rings()).override_failure_message(str(case)).is_equal(
			[] if case[2] == "" else [case[2]]
		)
	var snap: MatchSnapshot = _snapshot(50)  # The same objective read as a CLAIM.
	snap.mission_objectives[PLANT * MissionLoad.Obj.STRIDE + MissionLoad.Obj.KIND] = (
		MissionObjectiveDef.Kind.CLAIM
	)
	snap.mission_claim_progress.resize(snap.mission_obj_state.size() * Mission.CLAIM_TARGETS)
	snap.mission_claim_progress[PLANT * Mission.CLAIM_TARGETS] = 6
	var target: int = snap.index_of(PLANT_ID)
	_see(snap, snap.pos_x[target], snap.pos_y[target])
	_show(snap)
	assert_array(_rings()).is_equal(["ring_claim_4.svg"])  # 6 * 8 / 12.


func _rings() -> Array:
	return _textures(GROUND).filter(func(n: String) -> bool: return n.begins_with("ring"))


## The watch rings: only while UNSEEN is ACTIVE, one per row of its watcher the player sees, scaled
## by its sight over the art's 4 tiles; none for another player's rows or a blacked-out building.
func test_watch_rings_while_unseen_is_active() -> void:
	var snap: MatchSnapshot = _snapshot()
	var tank: int = snap.index_of(4)
	_see(snap, snap.pos_x[tank], snap.pos_y[tank])
	_show(snap)
	assert_bool(_textures(0).has("watch_ring.svg")).is_false()
	snap = _snapshot(1)
	snap.mission_obj_state[UNSEEN] = MissionObjectiveDef.State.ACTIVE
	_see(snap, snap.pos_x[tank], snap.pos_y[tank])
	_show(snap)
	var rings: Array = _textures(0).filter(func(n: String) -> bool: return n == "watch_ring.svg")
	assert_int(rings.size()).is_equal(1)
	var at: int = _textures(0).find("watch_ring.svg")
	var sight: float = float(snap.type_sight[snap.type_index[tank]]) / 4000.0
	assert_vector(_objects.mark_rect(0, at).size).is_equal_approx(
		MissionObjects.WATCH.get_size() * sight, Vector2(0.01, 0.01)
	)
	# Another watcher (player 3): player 2's rows show no ring.
	snap = _snapshot(2)
	snap.mission_obj_state[UNSEEN] = MissionObjectiveDef.State.ACTIVE
	snap.mission_objectives[UNSEEN * MissionLoad.Obj.STRIDE + MissionLoad.Obj.WATCHER] = 3
	_see(snap, snap.pos_x[tank], snap.pos_y[tank])
	_show(snap)
	assert_bool(_textures(0).has("watch_ring.svg")).is_false()
	# A blacked-out building of the watcher has no sight disc and no ring; a lit one has one.
	var plant: int = snap.index_of(PLANT_ID)
	for offline: int in [0, 100]:
		snap = _snapshot(3 + offline)
		snap.mission_obj_state[UNSEEN] = MissionObjectiveDef.State.ACTIVE
		_see(snap, snap.pos_x[plant], snap.pos_y[plant])
		snap.offline_until[plant] = offline + 50 if offline > 0 else 0
		_show(snap)
		assert_int(_textures(0).count("watch_ring.svg")).is_equal(1 if offline == 0 else 0)


## The own convoy's route: its dots from the current waypoint's leg on, over the shroud; none
## before the start or once done. The enemy's patrol, at the same indexes, never shows a dot.
func test_the_route_shows_its_dots_from_the_current_leg() -> void:
	var counts: Array = []
	for index: int in [-1, 1, 2, 3, 2 + MissionRoutes.ROUTE_HALTED]:
		var snap: MatchSnapshot = _snapshot(20 + index)
		snap.mission_route_index[0] = index  # The enemy's patrol.
		snap.mission_route_index[1] = index  # The own convoy.
		_show(snap)
		counts.append(_textures(SHOWN).count("route_dot.svg"))
		assert_int(_textures(GROUND).count("route_dot.svg")).is_equal(0)
	# Legs of 4 tiles: 4000 / 700 = 5 dots each; from index 1 both legs, from 2 the last one.
	assert_array(counts).is_equal([0, 10, 5, 0, 5])
	var enemy: MatchSnapshot = _snapshot(40)
	enemy.mission_route_index[0] = 1
	enemy.mission_route_index[1] = -1
	_show(enemy)
	assert_int(_textures(SHOWN).count("route_dot.svg")).is_equal(0)


## The marks are found again on a new tick only, and nothing at all without a mission.
func test_marks_are_found_on_a_new_tick_only_and_none_without_a_mission() -> void:
	var snap: MatchSnapshot = _snapshot(4)
	_show(snap)
	var builds: int = _objects.builds
	for _frame: int in 5:
		_objects.refresh()
	assert_int(_objects.builds).is_equal(builds)
	snap.mission_period = 0
	snap.tick = 5
	_objects.refresh()
	(
		assert_array(
			[_objects.mark_count(GROUND), _objects.mark_count(OVERHEAD), _objects.mark_count(SHOWN)]
		)
		. is_equal([0, 0, 0])
	)


## A map decal (P716w) lies on the ground like an item, at its cell's centre, once player 1 has
## explored that cell; not before.
func test_a_map_decal_lies_on_an_explored_cell() -> void:
	var map: MapDef = MapDef.new()
	var rows: PackedStringArray = PackedStringArray()
	for _row: int in 16:
		rows.append(".".repeat(16))
	map.rows = rows
	map.terrain = load("res://data/terrain/standard.tres") as TerrainSetDef
	map.decal_looks = [&"wreck"]
	map.decal_cells = [Vector2i(6, 9)]
	_runner.scenario.map = map
	var snap: MatchSnapshot = _snapshot(1)
	snap.fog.explored.fill(0)
	_show(snap)
	assert_bool(_textures(GROUND).has("wreck.svg")).is_false()
	snap = _snapshot(2)
	snap.fog.explored.fill(0)
	snap.fog.explored[snap.cell_of(6500, 9500)] = 1
	_show(snap)
	var at: int = _textures(GROUND).find("wreck.svg")
	assert_int(at).is_greater_equal(0)
	assert_vector(_objects.mark_rect(GROUND, at).get_center()).is_equal_approx(
		IsoProjection.ground_to_px(6500, 9500), Vector2(0.01, 0.01)
	)
	var art: Texture2D = load("res://assets/art/svg/missions/wreck.svg")
	assert_vector(_objects.mark_rect(GROUND, at).size).is_equal(art.get_size())  # Full size.
	# A fog that does not cover the local player (a spectator, an unsized fog) draws the decal, as
	# the other layers draw what the fog does not cover, and reads no cell of another player.
	snap = _snapshot(3)
	snap.fog = FogGrid.new()
	_show(snap)
	assert_bool(_textures(GROUND).has("wreck.svg")).is_true()


## The radar marks each flare's cell green (MinimapImage).
func test_the_radar_marks_the_flare() -> void:
	var snap: MatchSnapshot = _snapshot()
	var picture: MinimapImage = MinimapImage.new()
	picture.terrain_colours = auto_free(MapView.new()).colors
	assert_bool(picture.update(snap, 1)).is_true()
	assert_bool(picture.image().get_pixel(0, 0).is_equal_approx(MinimapImage.FLARE_MARK)).is_true()
