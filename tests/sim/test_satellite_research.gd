extends GdUnitTestSuite
## The satellite gate (plan row P845, ADR 0062 sections 5, 6 and 9), dormant until data uses it:
## `Stat.SATELLITE`, `Upgrades.locked` and its World wrapper, the drop in
## `Strike.apply_superweapon`,
## the charge restart in `Upgrades.finish`, `rebuild` ignoring the stat, `ScenarioDef.researched`
## and `PlayerView.upgrade_stat`. The fixture defs are the suite's own: a headquarters, a lab (the
## RESEARCH producer) and a space centre (kind REVEAL, charge `CHARGE`) of one faction.

const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const Strikes: GDScript = preload("res://tests/sim/support/strike_worlds.gd")
const CHARGE: int = 40
const RESEARCH_TICKS: int = 3
const COST: int = 100


## Two space centres, a site and the lab of player 1; player 2's headquarters and space centre.
## Ids follow add order: 1 hq, 2 lab, 3 space A, 4 space B, 5 enemy hq, 6 enemy space.
func _world(
	stat: int = UpgradeDef.Stat.SATELLITE, grant: bool = false, spawned: bool = false
) -> World:
	var hq: BuildingDef = _building(&"hq", World.Tab.STRUCTURES, 0)
	var lab: BuildingDef = _building(&"lab", World.Tab.RESEARCH, 0)
	var space: BuildingDef = _building(&"space", 0, CHARGE)
	space.strike_kind = Strike.Kind.REVEAL
	var up: UpgradeDef = UpgradeDef.new()
	up.id = &"eye"
	up.faction = &"fossil"
	up.cost = COST
	up.research_ticks = RESEARCH_TICKS
	up.requires = space
	up.stat = stat
	up.value = 100
	up.applies_to.assign([space])
	var faction: FactionDef = FactionDef.new()
	faction.id = &"fossil"
	faction.upgrades.append(up)
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(30, 20)
	scenario.player_count = 2
	scenario.rules = load(Rig.RULES_PATH) as RulesDef
	scenario.roster.assign([hq, lab, space])
	scenario.factions.append(faction)
	if spawned:
		# A space centre the scenario itself places, half charged at the load (SpawnDef).
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = 1
		spawn.unit = space
		spawn.count = 1
		spawn.origin_tile = Vector2i(20, 8)
		spawn.charge_elapsed_ticks = CHARGE / 2
		scenario.spawns.append(spawn)
	if grant:
		var entry: ResearchGrantDef = ResearchGrantDef.new()
		entry.player = 1
		entry.upgrade = up
		scenario.researched.append(entry)
	var world: World = World.from_scenario(scenario)
	Rig.reveal(world)
	world.add_building(1, _type(world, "hq"), 2, 2)
	world.add_building(1, _type(world, "lab"), 6, 2)
	world.add_building(1, _type(world, "space"), 2, 8)
	world.add_building(1, _type(world, "space"), 6, 8)
	world.add_building(2, _type(world, "hq"), 24, 14)
	world.add_building(2, _type(world, "space"), 14, 2)
	world.credits[1] = 1000
	world.credits[2] = 1000
	Strikes.stamp(world)
	return world


func _building(id: StringName, produces: int, charge: int) -> BuildingDef:
	var def: BuildingDef = BuildingDef.new()
	def.type_id = id
	def.faction = &"fossil"
	def.max_hp = 2000
	def.cost = 100
	def.armour = World.Armour.BUILDING
	def.footprint = Vector2i(3, 3)
	def.sight_range = 4000
	def.produces = produces
	def.charge_ticks = charge
	return def


func _type(world: World, id: String) -> int:
	return world.type_ids.find(StringName(id))


func _eye(world: World) -> int:
	return _type(world, "eye")


## QUEUE of the research through the sim, then steps until its bit is set (a bounded loop).
func _research(world: World) -> void:
	Strikes.step(world, [Command.queue(1, _eye(world))])
	for _tick: int in RESEARCH_TICKS + 2:
		if world.upgrades[1] & 1 == 1:
			return
		Strikes.step(world)


func _fire(world: World, id: int) -> bool:
	var command: Command = Command.superweapon(1, id, 0, 0)
	command.tick = world.tick
	return Strike.apply_superweapon(world, command)


func _kill(world: World, id: int) -> void:
	world.hp[world.index_of(id)] = 0
	Strikes.step(world)


func test_a_superweapon_on_a_locked_space_centre_is_dropped_then_taken_after_the_research() -> void:
	var world: World = _world()
	Strikes.run_to(world, Strikes.fire_tick(world, 3))
	assert_bool(_fire(world, 3)).is_false()
	assert_int(world.reveal_site[1]).is_equal(0)
	_research(world)
	assert_int(world.upgrades[1]).is_equal(1)
	Strikes.run_to(world, Strikes.fire_tick(world, 3))
	assert_bool(_fire(world, 3)).is_true()
	assert_int(world.reveal_site[1]).is_equal(3)


func test_finish_restarts_every_complete_row_of_the_listed_types_never_a_site() -> void:
	var world: World = _world()
	var site: int = world.add_building(1, _type(world, "space"), 10, 8)
	var site_row: int = world.index_of(site)
	world.build_left[site_row] = 5
	world.ready_tick[site_row] = 0
	var enemy_row: int = world.index_of(6)
	var enemy_ready: int = world.ready_tick[enemy_row]
	world.tick = 20
	assert_bool(Production.apply_queue(world, Command.queue(1, _eye(world)))).is_true()
	for _tick: int in RESEARCH_TICKS:
		Production.run(world)
	var restarted: int = world.tick + 1 + CHARGE
	assert_int(world.ready_tick[world.index_of(3)]).is_equal(restarted)
	assert_int(world.ready_tick[world.index_of(4)]).is_equal(restarted)  # The spare, too.
	assert_int(world.ready_tick[site_row]).is_equal(0)
	assert_int(world.ready_tick[enemy_row]).is_equal(enemy_ready)
	assert_int(world.ready_tick[world.index_of(1)]).is_equal(0)  # Not a listed type.


func test_a_space_centre_finished_after_the_research_charges_from_its_completion() -> void:
	var world: World = _world()
	_research(world)
	Strikes.run_to(world, world.tick + 10)
	var late: int = world.add_building(1, _type(world, "space"), 10, 8)
	assert_int(world.ready_tick[world.index_of(late)]).is_equal(world.tick + 1 + CHARGE)
	Strikes.run_to(world, Strikes.fire_tick(world, late) - 1)
	assert_bool(_fire(world, late)).is_false()  # Still charging.
	Strikes.run_to(world, Strikes.fire_tick(world, late))
	assert_bool(_fire(world, late)).is_true()


func test_the_bit_stays_after_the_space_centres_are_lost_and_a_rebuilt_one_charges_and_fires(
) -> void:
	var world: World = _world()
	_research(world)
	_kill(world, 3)
	_kill(world, 4)
	assert_int(world.index_of(3)).is_equal(-1)
	assert_int(world.upgrades[1]).is_equal(1)
	var rebuilt: int = world.add_building(1, _type(world, "space"), 10, 8)
	Strikes.stamp(world)
	assert_int(world.ready_tick[world.index_of(rebuilt)]).is_equal(world.tick + 1 + CHARGE)
	Strikes.run_to(world, Strikes.fire_tick(world, rebuilt))
	assert_bool(_fire(world, rebuilt)).is_true()
	assert_int(world.reveal_site[1]).is_equal(rebuilt)


func test_a_space_centre_lost_mid_research_does_not_stop_it() -> void:
	var world: World = _world()
	Strikes.step(world, [Command.queue(1, _eye(world))])
	_kill(world, 3)
	_kill(world, 4)
	for _tick: int in RESEARCH_TICKS + 1:
		Strikes.step(world)
	assert_int(world.upgrades[1]).is_equal(1)


func test_an_engineering_centre_lost_mid_research_pauses_it() -> void:
	var world: World = _world()
	Strikes.step(world, [Command.queue(1, _eye(world))])
	_kill(world, 2)
	for _tick: int in RESEARCH_TICKS + 3:
		Strikes.step(world)
	assert_int(world.upgrades[1]).is_equal(0)
	assert_int(world.queue_count[1 * World.TABS + World.Tab.RESEARCH]).is_equal(1)
	world.add_building(1, _type(world, "lab"), 10, 2)
	Strikes.stamp(world)
	for _tick: int in RESEARCH_TICKS + 2:
		Strikes.step(world)
	assert_int(world.upgrades[1]).is_equal(1)


func test_queue_is_refused_without_a_complete_space_centre() -> void:
	var world: World = _world()
	world.build_left[world.index_of(3)] = 5
	world.build_left[world.index_of(4)] = 5
	assert_bool(Production.apply_queue(world, Command.queue(1, _eye(world)))).is_false()
	assert_int(world.credits[1]).is_equal(1000)
	world.build_left[world.index_of(4)] = 0
	assert_bool(Production.apply_queue(world, Command.queue(1, _eye(world)))).is_true()
	assert_int(world.credits[1]).is_equal(1000 - COST)


func test_a_world_without_a_satellite_upgrade_is_never_locked() -> void:
	var world: World = _world(UpgradeDef.Stat.DAMAGE_DEALT)
	var space: int = _type(world, "space")
	assert_bool(Upgrades.reveal_locked(world, 1, space)).is_false()
	Strikes.run_to(world, Strikes.fire_tick(world, 3))
	assert_bool(_fire(world, 3)).is_true()
	var bare: World = World.new()
	bare.prepare()
	assert_bool(Upgrades.reveal_locked(bare, 1, 0)).is_false()


func test_the_pure_rule_locks_until_one_of_the_listed_bits_is_held() -> void:
	var stats: PackedInt32Array = PackedInt32Array([0, 3, 3])
	var firsts: PackedInt32Array = PackedInt32Array([0, 1, 2])
	var counts: PackedInt32Array = PackedInt32Array([1, 1, 2])
	var listed: PackedInt32Array = PackedInt32Array([7, 4, 4, 5])
	assert_int(Upgrades.satellite_mask(stats, firsts, counts, listed, 7)).is_equal(0)  # Damage.
	assert_int(Upgrades.satellite_mask(stats, firsts, counts, listed, 4)).is_equal(0b110)
	assert_int(Upgrades.satellite_mask(stats, firsts, counts, listed, 5)).is_equal(0b100)
	assert_int(Upgrades.satellite_mask(stats, firsts, counts, listed, 9)).is_equal(0)
	assert_bool(Upgrades.locked(0b110, 0b001)).is_true()
	assert_bool(Upgrades.locked(0b110, 0b010)).is_false()
	assert_bool(Upgrades.locked(0b110, 0b100)).is_false()
	assert_bool(Upgrades.locked(0, 0)).is_false()


func test_rebuild_leaves_the_modifier_tables_at_their_base_for_a_satellite() -> void:
	var world: World = _world()
	_research(world)
	assert_int(world.upgrades[1]).is_equal(1)
	for value: int in world.mod_dealt:
		assert_int(value).is_equal(Upgrades.BASE_PERCENT)
	for value: int in world.mod_taken:
		assert_int(value).is_equal(Upgrades.BASE_PERCENT)
	for value: int in world.mod_ammo:
		assert_int(value).is_equal(0)


func test_a_scenario_grant_sets_the_bit_and_starts_no_charge() -> void:
	var world: World = _world(UpgradeDef.Stat.SATELLITE, true)
	assert_int(world.upgrades[1]).is_equal(1)
	assert_int(world.upgrades[2]).is_equal(0)
	assert_bool(Upgrades.reveal_locked(world, 1, _type(world, "space"))).is_false()
	assert_bool(Upgrades.reveal_locked(world, 2, _type(world, "space"))).is_true()
	# The rows were added after the load at tick 0: the grant restarted nothing for them.
	assert_int(world.ready_tick[world.index_of(3)]).is_equal(1 + CHARGE)
	Strikes.run_to(world, Strikes.fire_tick(world, 3))
	assert_bool(_fire(world, 3)).is_true()


## A space centre placed by the scenario keeps its aged charge when the scenario also grants the
## research: the grant restarts no charge (ADR 0062 section 5).
func test_a_grant_keeps_the_aged_charge_of_a_scenario_space_centre() -> void:
	var plain: World = _world(UpgradeDef.Stat.SATELLITE, false, true)
	var granted: World = _world(UpgradeDef.Stat.SATELLITE, true, true)
	var row: int = 0  # The scenario's own row comes first, before the rig's buildings.
	assert_int(plain.type_index[row]).is_equal(_type(plain, "space"))
	assert_int(granted.upgrades[1]).is_equal(1)
	assert_int(granted.ready_tick[row]).is_equal(plain.ready_tick[row])
	assert_int(granted.ready_tick[row]).is_less(CHARGE)


func test_a_grant_for_a_missing_player_or_upgrade_is_skipped() -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(8, 8)
	scenario.player_count = 2
	scenario.rules = load(Rig.RULES_PATH) as RulesDef
	var stray: ResearchGrantDef = ResearchGrantDef.new()
	stray.player = 1
	stray.upgrade = UpgradeDef.new()
	var absent: ResearchGrantDef = ResearchGrantDef.new()
	absent.player = 9
	scenario.researched.assign([stray, absent, null])
	var world: World = World.from_scenario(scenario)
	assert_int(world.upgrades[1]).is_equal(0)


func test_two_runs_give_one_hash() -> void:
	var hashes: Array[int] = []
	for _run: int in 2:
		var world: World = _world()
		Strikes.run_to(world, 5)
		_research(world)
		Strikes.run_to(world, Strikes.fire_tick(world, 3))
		Strikes.step(world, [Command.superweapon(1, 3, 0, 0)])
		hashes.append(world.state_hash())
	assert_int(hashes[0]).is_equal(hashes[1])
	assert_int(hashes[0]).is_not_equal(0)


func test_the_player_view_holds_the_worlds_upgrade_tables_and_own_bits() -> void:
	var world: World = _world()
	_research(world)
	var view: PlayerView = PlayerView.of(world, 1)
	assert_array(view.upgrade_stat).is_equal(world.upgrade_stat)
	assert_int(view.upgrade_stat[0]).is_equal(UpgradeDef.Stat.SATELLITE)
	assert_int(view.upgrades).is_equal(world.upgrades[1])
	assert_array(view.upgrade_types).is_equal(world.upgrade_types)
	assert_int(PlayerView.of(world, 2).upgrades).is_equal(0)
	var space: int = _type(world, "space")
	var mask: int = Upgrades.satellite_mask(
		view.upgrade_stat,
		view.upgrade_type_first,
		view.upgrade_type_count,
		view.upgrade_types,
		space
	)
	assert_bool(Upgrades.locked(mask, view.upgrades)).is_equal(
		Upgrades.reveal_locked(world, 1, space)
	)
