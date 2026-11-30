extends GdUnitTestSuite
## Artillery splash (ECO1s2, ADR 0064 sections 1 to 7 and 10): `Combat._splash` and its two callers,
## `advance_projectiles` (a landed shell) and `fire` (the full-pool hitscan). Hand-built Worlds on
## the open 20 x 12 map: a shooter (type 0, owner 1, row 0) with a shell weapon of 100 damage
## against (50, 100, 0, 100) percent, a range of 8000, a speed of 600 and the blast the case sets,
## and a mark (type 1, owner 2, light) 3000 west of it at (5000, 6000), where the shell lands.
## Bystanders stand around that point. The share is `World.splash_percent` (set by hand, 50 unless a
## case says). Nothing here runs the other phases, so a row never moves between the shot and the
## landing; the full-match cases at the end step the whole sim.

const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const RULES_PATH: String = "res://data/dev/arena/rules.tres"
const IMPACT: int = World.Event.IMPACT
const DIED: int = World.Event.DIED
const STRIDE: int = World.EVENT_STRIDE
const SPLASH_CHECKS: int = World.Stat.SPLASH_CHECKS
const REACH: int = 8000
const HP: int = 1000
## The shooter's hp: no case means to kill it.
const TOUGH_HP: int = 100000
## The types of `_defs`, in order.
const GUN: int = 0
const LIGHT_MARK: int = 1
const INFANTRY_MARK: int = 2
const HEAVY_MARK: int = 3
const BUILDING_MARK: int = 4
const AIRCRAFT: int = 5
const DRONES: int = 6
## Where the shell lands: the mark's position.
const LAND: Vector2i = Vector2i(5000, 6000)
const BLAST: int = 1000


func test_dormant_with_a_zero_share_or_a_zero_blast() -> void:
	for case: Array in [[0, BLAST], [50, 0], [0, 0]]:
		var world: World = _scene(case[1])
		world.splash_percent = case[0]
		var near: int = _put(world, 2, LIGHT_MARK, 100, 0)
		var impact: Array = _land(world)
		assert_int(world.hp[near]).override_failure_message(str(case)).is_equal(HP)
		assert_int(world.hp[1]).is_equal(HP - 100)
		assert_int(world.stats[SPLASH_CHECKS]).override_failure_message(str(case)).is_equal(0)
		# [IMPACT, shell, x, y, target, weapon, owner, radius]: the owner always, no radius.
		assert_array(impact).is_equal([IMPACT, 1, LAND.x, LAND.y, 2, 0, 1, 0])


func test_the_record_carries_the_owner_and_the_radius_used() -> void:
	var world: World = _scene(BLAST)
	var impact: Array = _land(world)
	assert_array(impact).is_equal([IMPACT, 1, LAND.x, LAND.y, 2, 0, 1, BLAST])
	# The same shell fired by owner 2 at an owner 1 mark names owner 2.
	var swapped: World = _scene(BLAST)
	swapped.owner[0] = 2
	swapped.owner[1] = 1
	assert_array(_land(swapped)).is_equal([IMPACT, 1, LAND.x, LAND.y, 2, 0, 2, BLAST])


func test_the_radius_edge_is_inclusive_on_an_axis_and_on_a_diagonal() -> void:
	var world: World = _scene(BLAST)
	var west_in: int = _put(world, 2, LIGHT_MARK, -BLAST, 0)
	var west_out: int = _put(world, 2, LIGHT_MARK, -BLAST - 1, 0)
	var north_in: int = _put(world, 2, LIGHT_MARK, 0, -BLAST)
	var north_out: int = _put(world, 2, LIGHT_MARK, 0, BLAST + 1)
	# 600 and 800: a 3-4-5 triangle, 1000 away exactly; 601 and 800 is 1000.4 away.
	var diag_in: int = _put(world, 2, LIGHT_MARK, 600, 800)
	var diag_out: int = _put(world, 2, LIGHT_MARK, 601, 800)
	_land(world)
	for row: int in [west_in, north_in, diag_in]:
		assert_int(world.hp[row]).is_equal(HP - 50)
	for row: int in [west_out, north_out, diag_out]:
		assert_int(world.hp[row]).is_equal(HP)


func test_the_share_truncates_and_a_hit_of_one_stays_one() -> void:
	# [damage, share percent, hit on the light mark (percent 100), splash]
	for case: Array in [[7, 50, 7, 3], [1, 50, 1, 1], [5, 10, 5, 1], [100, 30, 100, 30]]:
		var world: World = _scene(BLAST, case[0])
		world.splash_percent = case[1]
		var near: int = _put(world, 2, LIGHT_MARK, 200, 0)
		_land(world)
		assert_int(HP - world.hp[1]).override_failure_message(str(case)).is_equal(case[2])
		assert_int(HP - world.hp[near]).override_failure_message(str(case)).is_equal(case[3])


func test_the_primary_target_takes_the_full_hit_only() -> void:
	var world: World = _scene(BLAST)
	_land(world)
	assert_int(world.hp[1]).is_equal(HP - 100)


func test_own_neutral_buildings_and_aircraft_are_skipped() -> void:
	var world: World = _scene(BLAST)
	var own: int = _put(world, 1, LIGHT_MARK, 100, 0)
	var neutral: int = _put(world, 0, LIGHT_MARK, -100, 0)
	var building: int = world.add_building(2, BUILDING_MARK, 5, 6) - 1
	var site: int = world.add_building(2, BUILDING_MARK, 4, 6) - 1
	world.build_left[site] = 5000
	var plane: int = _put(world, 2, AIRCRAFT, 0, 200)
	var drone: int = _put(world, 2, DRONES, 0, -200)
	var enemy: int = _put(world, 2, LIGHT_MARK, 0, 300)
	var hp_before: Array[int] = []
	for row: int in [own, neutral, building, site, plane, drone]:
		hp_before.append(world.hp[row])
	_land(world)
	var at: int = 0
	for row: int in [own, neutral, building, site, plane, drone]:
		assert_int(world.hp[row]).override_failure_message("row %d" % row).is_equal(hp_before[at])
		at += 1
	assert_int(world.hp[enemy]).is_equal(HP - 50)


func test_an_enemy_unit_inside_a_footprint_is_hit() -> void:
	var world: World = _scene(BLAST)
	world.add_building(2, BUILDING_MARK, 4, 5)
	# The building covers tile (4, 5), the unit drives out of it: a unit, so hit.
	var leaving: int = _put(world, 2, LIGHT_MARK, -500, -500)
	_land(world)
	assert_int(world.hp[leaving]).is_equal(HP - 50)


func test_a_gone_target_still_splashes_where_the_shell_came_down() -> void:
	var world: World = _scene(BLAST)
	var near: int = _put(world, 2, LIGHT_MARK, 300, 0)
	Combat.fire(world)
	world.hp[1] = 0
	world.remove_dead()
	var near_now: int = near - 1  # The mark's row left, so the rows above it moved down one.
	var impact: Array = []
	for _pass: int in 20:
		world.events.clear()
		Combat.advance_projectiles(world)
		for record: Array in _records(world, IMPACT):
			impact = record
		if not impact.is_empty():
			break
	# Target 0 (gone), the radius still written, and the bystander took the share.
	assert_array(impact).is_equal([IMPACT, 1, LAND.x, LAND.y, 0, 0, 1, BLAST])
	assert_int(world.hp[near_now]).is_equal(HP - 50)


func test_armour_percent_zero_leaves_the_class_untouched() -> void:
	var world: World = _scene(BLAST)
	var heavy: int = _put(world, 2, HEAVY_MARK, 100, 0)
	var infantry: int = _put(world, 2, INFANTRY_MARK, -100, 0)
	_land(world)
	assert_int(world.hp[heavy]).is_equal(HP)
	# 100 damage at 50 percent is 50; the share of that is 25.
	assert_int(world.hp[infantry]).is_equal(HP - 25)


func test_the_armour_percent_scales_the_splash() -> void:
	var world: World = _scene(BLAST)
	var light: int = _put(world, 2, LIGHT_MARK, 100, 0)
	var infantry: int = _put(world, 2, INFANTRY_MARK, -100, 0)
	_land(world)
	assert_int(HP - world.hp[light]).is_equal(50)
	assert_int(HP - world.hp[infantry]).is_equal(25)


func test_upgrade_modifiers_apply_alone_and_together() -> void:
	var cases: Array = [
		[100, 100, 50, 100], [200, 100, 100, 200], [100, 60, 30, 60], [200, 60, 60, 120]
	]
	for case: Array in cases:
		var world: World = _scene(BLAST)
		var near: int = _put(world, 2, LIGHT_MARK, 100, 0)
		Upgrades.rebuild(world)
		world.mod_dealt[1 * world.weapon_damage.size() + 0] = case[0]
		world.mod_taken[2 * world.type_ids.size() + LIGHT_MARK] = case[1]
		_land(world)
		# The primary and the bystander are both light marks of owner 2.
		assert_int(HP - world.hp[1]).override_failure_message(str(case)).is_equal(case[3])
		assert_int(HP - world.hp[near]).override_failure_message(str(case)).is_equal(case[2])


func test_the_floor_never_lets_a_hit_of_one_or_more_vanish() -> void:
	var world: World = _scene(BLAST, 1)
	world.splash_percent = 1
	var near: int = _put(world, 2, LIGHT_MARK, 100, 0)
	_land(world)
	assert_int(world.hp[near]).is_equal(HP - 1)


func test_two_shells_on_overlapping_circles_add_and_their_records_keep_slot_order() -> void:
	var world: World = _scene(BLAST)
	# A second gun (row 2) and its mark (row 3), 1200 north of the first pair; the bystander in
	# the middle of the two landing points is inside both circles.
	var gun: int = _put(world, 1, GUN, 3000, 1200)
	var mark: int = _put(world, 2, LIGHT_MARK, 0, 1200)
	var between: int = _put(world, 2, LIGHT_MARK, 0, 600)
	var only_first: int = _put(world, 2, LIGHT_MARK, 0, -700)
	world.target[0] = 2
	world.target[gun] = world.unit_id[mark]
	Combat.fire(world)
	var impacts: Array[Array] = []
	for _pass: int in 20:
		world.events.clear()
		Combat.advance_projectiles(world)
		impacts.append_array(_records(world, IMPACT))
		if impacts.size() == 2:
			break
	assert_int(impacts.size()).is_equal(2)
	assert_int(impacts[0][1]).is_equal(1)
	assert_int(impacts[1][1]).is_equal(2)
	assert_int(HP - world.hp[between]).is_equal(100)
	assert_int(HP - world.hp[only_first]).is_equal(50)
	# Each primary took the full hit and the other circle's share: 1200 is outside 1000.
	assert_int(world.hp[1]).is_equal(HP - 100)
	assert_int(world.hp[mark]).is_equal(HP - 100)


func test_a_full_pool_splashes_the_same_rows_with_no_impact() -> void:
	var world: World = _scene(BLAST, 100, 1)
	var gun: int = _put(world, 1, GUN, 3000, 3000)
	var mark: int = _put(world, 2, LIGHT_MARK, 0, 3000)
	var near: int = _put(world, 2, LIGHT_MARK, 100, 3000)
	var far: int = _put(world, 2, LIGHT_MARK, 100, 3000 + BLAST + 1)
	world.target[0] = 2
	world.target[gun] = world.unit_id[mark]
	Combat.fire(world)
	# Row 0 took the only slot; row `gun` fired as a hitscan and landed at once.
	assert_int(world.projectile_overflow).is_equal(1)
	assert_array(_records(world, IMPACT)).is_empty()
	assert_int(HP - world.hp[mark]).is_equal(100)
	assert_int(HP - world.hp[near]).is_equal(50)
	assert_int(world.hp[far]).is_equal(HP)
	assert_int(world.hp[1]).is_equal(HP)  # The first shell is still in flight.
	assert_int(world.stats[SPLASH_CHECKS]).is_equal(world.unit_count())


func test_splash_checks_counts_the_rows_tested_once_per_call() -> void:
	var world: World = _scene(BLAST)
	for k: int in 5:
		_put(world, 2, LIGHT_MARK, 3000 + k * 100, 3000)
	var rows: int = world.unit_count()
	var tested: int = Combat._splash(world, LAND.x, LAND.y, 0, 1, -1)
	assert_int(tested).is_equal(rows)
	assert_int(world.stats[SPLASH_CHECKS]).is_equal(rows)
	Combat._splash(world, LAND.x, LAND.y, 0, 1, -1)
	assert_int(world.stats[SPLASH_CHECKS]).is_equal(2 * rows)


func test_the_same_match_twice_gives_the_same_hashes_with_splash_on() -> void:
	var first: Array[int] = _match_hashes(50, BLAST)
	var again: Array[int] = _match_hashes(50, BLAST)
	assert_array(first).is_equal(again)
	var off: Array[int] = _match_hashes(0, BLAST)
	assert_array(first).is_not_equal(off)


func test_the_gdscript_and_native_runs_end_on_the_same_hash(
	impl: int, _test_parameters := _both()
) -> void:
	var reference: World = _crowd(50, BLAST)
	for _tick: int in 90:
		Sim.step(reference, [])
	var world: World = _crowd(50, BLAST)
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.FLOW)).is_empty()
	for _tick: int in 90:
		Sim.step(world, [])
	assert_int(world.state_hash()).is_equal(reference.state_hash())


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## A crowd of owner 2 marks in front of two owner 1 guns on a 20 x 12 map, stepped by the sim.
func _crowd(share: int, blast: int) -> World:
	var world: World = _scene(blast, 100, 1)
	world.splash_percent = share
	_put(world, 1, GUN, 3000, 1500)
	for k: int in 12:
		_put(world, 2, LIGHT_MARK, -450 + (k % 4) * 300, -300 + (k / 4) * 300)
	Rig.reveal(world)
	return world


func _match_hashes(share: int, blast: int) -> Array[int]:
	var world: World = _crowd(share, blast)
	var hashes: Array[int] = []
	for tick: int in 90:
		Sim.step(world, [])
		if (tick + 1) % Replay.CHECKPOINT_PERIOD == 0:
			hashes.append(world.state_hash())
	return hashes


## A World with the shooter (row 0, id 1) at (8000, 6000) targeting the light mark (row 1, id 2)
## at LAND, the weapon's damage `damage`, its blast `blast` and a 50 percent share; `pool` slots.
func _scene(blast: int, damage: int = 100, pool: int = 512) -> World:
	var weapon: WeaponDef = WeaponDef.new()
	weapon.id = &"lob"
	weapon.range = REACH
	weapon.min_range = 0
	weapon.damage = damage
	weapon.cooldown_ticks = 100
	weapon.projectile_speed = 600
	weapon.vs_armour = PackedInt32Array([50, 100, 0, 100])
	weapon.blast_milli = blast
	var rules: RulesDef = (load(RULES_PATH) as RulesDef).duplicate() as RulesDef
	rules.max_projectiles = pool
	rules.splash_percent = 50
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(20, 12)
	scenario.player_count = 2
	scenario.rules = rules
	scenario.roster.assign(_defs(weapon))
	var world: World = World.from_scenario(scenario)
	Rig.reveal(world)
	world.add_unit(1, GUN, 8000, 6000)
	world.add_unit(2, LIGHT_MARK, LAND.x, LAND.y)
	world.target[0] = 2
	return world


func _defs(weapon: WeaponDef) -> Array[UnitDef]:
	var defs: Array[UnitDef] = [
		_def(&"gun", 0, TOUGH_HP, weapon),
		_def(&"light_mark", 1, HP),
		_def(&"infantry_mark", 0, HP),
		_def(&"heavy_mark", 2, HP),
	]
	var building: BuildingDef = BuildingDef.new()
	building.type_id = &"wall"
	building.armour = World.Armour.BUILDING
	building.max_hp = HP
	building.sight_range = 9000
	building.acquire_range = 5500
	defs.append(building)
	var plane: UnitDef = _def(&"plane", 1, HP)
	plane.move_class = World.MoveClass.AIR
	defs.append(plane)
	var drones: UnitDef = _def(&"drones", 0, HP)
	drones.move_class = World.MoveClass.AIR
	drones.low_flying = true
	defs.append(drones)
	return defs


func _def(id: StringName, armour: int, hp: int, weapon: WeaponDef = null) -> UnitDef:
	var def: UnitDef = UnitDef.new()
	def.type_id = id
	def.speed = 120
	def.radius = 300
	def.selection_radius = 350
	def.formation_spacing = 900
	def.max_hp = hp
	def.armour = armour
	def.sight_range = 9000
	def.acquire_range = 5500
	def.weapon = weapon
	return def


## Adds a row of `type` for `owner` at LAND plus the offset and gives it HP; returns its row.
func _put(world: World, owner: int, type: int, dx: int, dy: int) -> int:
	var row: int = world.add_unit(owner, type, LAND.x + dx, LAND.y + dy) - 1  # id to row
	if type != GUN:
		world.hp[row] = HP
	return row


## Fires the shot of row 0 and runs PROJECTILES until the IMPACT; returns that record.
func _land(world: World) -> Array:
	Combat.fire(world)
	for _pass: int in 60:
		world.events.clear()
		Combat.advance_projectiles(world)
		var found: Array[Array] = _records(world, IMPACT)
		if not found.is_empty():
			return found[0]
	return []


func _records(world: World, kind: int) -> Array[Array]:
	var found: Array[Array] = []
	for at: int in range(0, world.events.size(), STRIDE):
		if world.events[at] == kind:
			found.append(Array(world.events.slice(at, at + STRIDE)))
	return found
