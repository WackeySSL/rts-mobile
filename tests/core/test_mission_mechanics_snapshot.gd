extends GdUnitTestSuite
## The mechanics in the snapshot and the summary (plan row P726, ADR 0056 sections 6 to 8, 13 and
## 14), on the P701 rig plus player 2's 2 x 2 lockup (id 8, group `hold`, tile (13, 1)) holding
## two of player 1's rifle squads (site `cells`, group `crew`) and an item `box` at tile (5, 8).
## The fog holds in every list: an item the mission's player has not found is masked, and a site
## names its holding building only while that player sees a cell of it or keeps its last-seen
## record.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const LOCKUP_ID: int = 8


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
	var mission: MissionRulesDef = scenario.mission
	mission.groups.append_array([Rig.group(&"hold", 2, 0), Rig.group(&"crew", 1, 0)])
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
	item.cell = Vector2i(5, 8)
	item.delivery = &"home"
	mission.items = [item]
	return scenario


func _world() -> World:
	var scenario: ScenarioDef = _scenario()
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))


func _capture(world: World) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	return snap


## An item the mission's player has not found is copied masked: state -1, no place, no holder, no
## cell in its record, and no other player's found bit; once found it is copied as it stands, with
## the player's own found bit only.
func test_an_unfound_item_is_masked() -> void:
	var world: World = _world()
	world.mission_item_found[0] = 1 << 2  # Player 2 has found it, player 1 not.
	var snap: MatchSnapshot = _capture(world)
	var cell: int = MissionLoad.Item.CELL_X
	var masked: Array = [
		snap.mission_item_state[0],
		snap.mission_item_x[0],
		snap.mission_item_y[0],
		snap.mission_item_holder[0],
		snap.mission_item_found[0],
		snap.mission_items[cell],
		snap.mission_items[MissionLoad.Item.CELL_Y],
	]
	assert_array(masked).is_equal([-1, 0, 0, 0, 0, 0, 0])
	assert_array(Array(world.mission_items.slice(0, 2))).is_equal([5, 8])  # The World keeps it.
	world.mission_item_found[0] |= 1 << 1
	snap = _capture(world)
	var shown: Array = [snap.mission_item_state[0], snap.mission_item_x[0], snap.mission_item_y[0]]
	assert_array(shown).is_equal([MissionItemDef.State.LYING, 5500, 8500])
	assert_array([snap.mission_items[cell], snap.mission_item_found[0]]).is_equal([5, 2])


## The ITEM events go under the same fog: an enemy's find of an item the player has not found
## carries no state, place, holder or found bit; one the player has found keeps them but the
## enemy's bit.
func test_item_events_are_masked_like_the_items() -> void:
	var world: World = _world()
	var event: PackedInt32Array = PackedInt32Array([World.Event.ITEM, 0, 5500, 8500, 0, 0, 4, 0])
	world.events.append_array(event)
	var snap: MatchSnapshot = _capture(world)
	var at: int = snap.events.size() - World.EVENT_STRIDE
	assert_array(Array(snap.events.slice(at))).is_equal([World.Event.ITEM, 0, 0, 0, -1, 0, 0, 0])
	world.events[world.events.size() - 2] = 6  # Players 1 and 2.
	snap = _capture(world)
	assert_array(Array(snap.events.slice(at))).is_equal(
		[World.Event.ITEM, 0, 5500, 8500, 0, 0, 2, 0]
	)


## A site's holding building: 0 while the mission's player sees no cell of it, its id once a cell
## is seen, and still its id after the fog closes again while the player keeps a last-seen record;
## 0 again when the record goes.
func test_a_holding_building_is_named_only_once_seen_or_remembered() -> void:
	var world: World = _world()
	var fog: FogGrid = world.fog
	fog.visible.fill(0)
	world.ghost_count.fill(0)
	assert_array(Array(_capture(world).mission_site_holding)).is_equal([0])
	var origin: Vector2i = world.footprint_origin(world.index_of(LOCKUP_ID))
	fog.visible[(origin.y + 1) * fog.cols + origin.x + 1] = 1  # Player 1's block, one cell.
	assert_array(Array(_capture(world).mission_site_holding)).is_equal([LOCKUP_ID])
	fog.visible.fill(0)
	var first: int = 1 * world.ghost_cap
	world.ghost_id[first] = LOCKUP_ID
	world.ghost_count[1] = 1
	assert_array(Array(_capture(world).mission_site_holding)).is_equal([LOCKUP_ID])
	world.ghost_count[1] = 0
	assert_array(Array(_capture(world).mission_site_holding)).is_equal([0])
	fog.visible[fog.cells + (origin.y + 1) * fog.cols + origin.x + 1] = 1  # Player 2's fog only.
	assert_array(Array(_capture(world).mission_site_holding)).is_equal([0])
	world.mission_player = 2  # The same fog, read for player 2 as the mission's player.
	assert_array(Array(_capture(world).mission_site_holding)).is_equal([LOCKUP_ID])


## Stepped through the fog and LastSeen: a rifle beside the lockup sees it and the site names it;
## with every own unit far away the fog closes over it and the last-seen record keeps it named.
func test_the_last_seen_record_keeps_the_holding_building_named() -> void:
	var world: World = _world()
	for _tick: int in 9:
		_park(world, Vector2i(12500, 4500))
		Sim.step(world, [])
	var snap: MatchSnapshot = _capture(world)
	assert_bool(BuildingLayer.is_seen(snap, 1, snap.unit_id.find(LOCKUP_ID))).is_true()
	assert_int(snap.mission_site_holding[0]).is_equal(LOCKUP_ID)
	for _tick: int in 9:
		_park(world, Vector2i(1500, 14500))
		Sim.step(world, [])
	snap = _capture(world)
	assert_bool(BuildingLayer.is_seen(snap, 1, snap.unit_id.find(LOCKUP_ID))).is_false()
	assert_int(snap.mission_site_holding[0]).is_equal(LOCKUP_ID)


## Puts player 1's rifles (2 and 3) at `at` and its barracks' sight aside.
func _park(world: World, at: Vector2i) -> void:
	for id: int in [2, 3]:
		var row: int = world.index_of(id)
		world.pos_x[row] = at.x
		world.pos_y[row] = at.y
		world.goal_x[row] = at.x
		world.goal_y[row] = at.y


## The mechanics' arrays equal the World's (hand-filled), and a later write to the World reaches no
## earlier snapshot.
func test_the_mechanics_are_copied_and_kept() -> void:
	var world: World = _world()
	world.mission_item_found[0] = 1 << 1
	world.mission_member_state.fill(MissionGroupDef.MemberState.LIVE)
	world.mission_plant_progress = PackedInt32Array([3, 6])
	world.mission_claim_progress = PackedInt32Array([9])
	world.mission_site_freed[0] = 12
	var snap: MatchSnapshot = _capture(world)
	for name: StringName in [
		&"mission_member_state",
		&"mission_sites",
		&"mission_site_freed",
		&"mission_items",
		&"mission_item_state",
		&"mission_item_x",
		&"mission_item_y",
		&"mission_item_holder",
		&"mission_item_found",
		&"mission_plant_progress",
		&"mission_claim_progress",
	]:
		assert_array(Array(snap.get(name))).override_failure_message(name).is_equal(
			Array(world.get(name))
		)
	world.mission_plant_progress[0] = 99
	world.mission_site_freed[0] = 77
	world.mission_member_state[0] = MissionGroupDef.MemberState.CLAIMED
	assert_array([snap.mission_plant_progress[0], snap.mission_site_freed[0]]).is_equal([3, 12])
	assert_int(snap.mission_member_state[0]).is_equal(MissionGroupDef.MemberState.LIVE)


## The summary counts the sites' EXTRACTED captives and the DELIVERED items, for a mission only.
func test_the_summary_counts_rescued_captives_and_delivered_items() -> void:
	var world: World = _world()
	var crew: int = world.mission_sites[MissionLoad.Site.GROUP]
	var first: int = world.mission_groups[crew * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST]
	world.mission_member_state[first] = MissionGroupDef.MemberState.EXTRACTED
	world.mission_member_state[0] = MissionGroupDef.MemberState.EXTRACTED  # Not a captive.
	world.mission_item_state[0] = MissionItemDef.State.DELIVERED
	world.mission_item_found[0] = 1 << 1
	var snap: MatchSnapshot = _capture(world)
	var summary: MatchSummary = MatchSummary.from_snapshot(
		snap, &"normal", &"m", 1, false, &"", &"fossil", &"c1m1"
	)
	assert_array([summary.captives_rescued, summary.items_delivered]).is_equal([1, 1])
	var skirmish: MatchSummary = MatchSummary.from_snapshot(snap, &"normal", &"m", 1, false)
	assert_array([skirmish.captives_rescued, skirmish.items_delivered]).is_equal([0, 0])


## Two sites sharing one captive group count its EXTRACTED members once.
func test_two_sites_on_one_group_count_its_rescued_once() -> void:
	var scenario: ScenarioDef = _scenario()
	var second: MissionCaptiveDef = scenario.mission.captives[0].duplicate()
	second.id = &"annex"
	scenario.mission.captives.append(second)
	scenario.spawns[scenario.spawns.size() - 1].unit.carry_slots = 4
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
	var crew: int = world.mission_sites[MissionLoad.Site.GROUP]
	var first: int = world.mission_groups[crew * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST]
	for slot: int in range(first, first + world.mission_group_size[crew]):
		world.mission_member_state[slot] = MissionGroupDef.MemberState.EXTRACTED
	var summary: MatchSummary = MatchSummary.from_snapshot(
		_capture(world), &"normal", &"m", 1, false, &"", &"fossil", &"c1m1"
	)
	assert_int(summary.captives_rescued).is_equal(4)
