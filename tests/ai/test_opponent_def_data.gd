extends GdUnitTestSuite
## The opponent AI's data (plan row P175, ADR 0030 section 6): the three difficulty files, the two
## `OpponentDef` files and the six build orders in `data/ai/`. The numbers are pinned as the ADR
## states them, every type id is a type of the def's own faction with its requirement before it,
## each build order can be built in order, the weak tier has no radar, only the strong tier has a
## strike building, the ignored inherited fields of `AiDef` are at their defaults, and the script
## defaults equal the files (Normal's, the fossil file's).

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const FACTION_PATHS: Dictionary[String, String] = {
	"fossil": "res://data/factions/fossil.tres", "renew": "res://data/factions/renew.tres"
}
const UNIT_DIR: String = "res://data/units/"
const FROZEN_UNIT_DIR: String = "res://data/dev/arena/units/"
const TIER_NAMES: Array[String] = ["weak", "standard", "strong"]
## The fields that are off by default, with their script defaults (P274): the frozen arena's level
## files name none of them, so they play as before; the shipped files turn them on.
const _OFF_BY_DEFAULT: Dictionary[String, int] = {
	"mend_below_percent": 0,
	"mend_floor": 0,
	"repair_retreat_percent": 0,
	"medic_per_squads": 0,
	"aa_per_seen_aircraft": 0,
	"aa_max": 0,
	"research_floor": 0,
	"tech_army_value_min": 0,
	"hold_in_waves": 0,
	"search_hold_ticks": 0,
	"search_explored_percent": 0,  # Close-out row, so the frozen files keep P250c's centre rule.
	"search_stale_ticks": 0,
	"assembly_tiles": 0,  # AI2a, so the frozen files keep one order a wave and P180's retreats.
	"assembly_reach_tiles": 0,
	"assembly_percent": 0,
	"assembly_ticks": 0,
	"press_trade_percent": 0,
	"collapse_percent": 0,
	"collapse_ratio_percent": 0,
	"assembly_window_percent": 0,
	"press_sight_margin_milli": 0,
	"recall_wave_percent": 0,
	"siege_radius_tiles": 0,  # AI2b, so the frozen files keep the attack-move past buildings.
	"siege_units_percent": 0,
	"siege_finish_ticks": 0,  # Close-out M1, so the frozen files keep one siege order a target.
	"search_visit_tiles": 0,  # P866, so the frozen files keep the last stand off.
	"sweep_hold_ticks": 0,
	"mine_target": 0,
	"mine_layers": 0,
	"drones_max": 0,  # Row 218 PR 1, so the frozen files keep their drone-free waves.
	"ore_stage_aware": 0,  # Row 104, so the frozen files keep the aim they latched.
	"walk_after_refinery": 0,  # Row 106, so the frozen files keep the ring order.
	"dock_cut_max": 0,  # Row 134, so the frozen files keep their sites.
	"raid_recovery": 0,  # Row 278, so the frozen files never recover.
	"rebuild_hq": 0,  # P867, so the frozen files never rebuild.
	"exit_guard": 0,  # Row 150, so the frozen files keep their sites.
	"exit_guard_producers": 0,  # P1215-2, so the frozen files keep their sites.
	"exit_guard_pockets": 0,  # Row 210, so the frozen files keep their sites.
	"adapt_army_percent": 0,  # ADR 0069, so the frozen files never adapt.
	"adapt_defence_percent": 0,  # ADR 0069, so the frozen files never adapt.
	"adapt_floor": 0,  # ADR 0069, so the frozen files never adapt.
	"adapt_window_ticks": 0,  # ADR 0069, so the frozen files never adapt.
	"adapt_wave_percent": 0,  # ADR 0069, so the frozen files never adapt.
	"adapt_counter_percent": 0,  # Row 278, so the frozen files keep their mix.
	"raid_size": 0,  # P251, so the frozen files keep their aircraft on the pads.
	"raid_aa_radius_tiles": 0,  # P251, so the frozen files keep their aircraft on the pads.
	"air_retreat_percent": 0,  # P251, so the frozen files keep their aircraft on the pads.
	"air_guard": 0,  # P251, so the frozen files keep their aircraft on the pads.
	"air_escort": 0,  # P251, so the frozen files keep their aircraft on the pads.
	"uses_sweep": 0,  # P848, so the frozen files never fire a sweep.
}
## Off-by-default fields that only Hard's file turns on (ADR 0036 section 14: Hard's escort).
const _HARD_ONLY: Array[String] = ["air_escort"]
## Row 242 (AI-H1, Michael 2026-12-16): Normal's file moved off these script defaults, which keep
## the values the frozen `perf_ai` files play with (pinned below).
const _NORMAL_TUNED: Dictionary[String, int] = {"wave_jitter_ticks": 300}
const _AIR_FIELDS: Array[String] = [
	"aa_type", "fighter_type", "bomber_type", "air_weights", "fighter_seen_weight"
]
## ADR 0030 section 6's table (its two mend rows from P274, ADR 0037 section 4): per level, in the
## field order of `_LEVEL_FIELDS`.
const _LEVEL_FIELDS: Array[String] = [
	"build_order_tier",
	"reaction_ticks",
	"harvesters_per_refinery",
	"refineries_max",
	"factories_max",
	"defences_max",
	"scout_first_tick",
	"scout_interval_ticks",
	"wave_first_tick",
	"wave_first_strength",
	"wave_growth_percent",
	"wave_jitter_ticks",
	"all_in_tick",
	"retreat_percent",
	"retreat_ratio_percent",
	"unit_retreat_hp_percent",
	"focus_fire",
	"counter_percent",
	"uses_strike",
	"mend_below_percent",
	"mend_floor",
	"repair_retreat_percent",
	"medic_per_squads",
	"repair_wave_retreat",
	"commands_per_think_max",
	"income_percent",
]
const _LEVELS: Dictionary[String, Array] = {
	# Row 242 (Michael, E2-E4): jitter 450 -> 2700, all-in 12600 -> 0, retreat 0/0 -> 50/150.
	# Row 253 (Michael, P1): the first wave 6300 -> 10800 (12:00).
	# Row 276: the income 100 -> 25, a handicap on Skirmish Easy only.
	"easy":
	[0, 90, 1, 1, 1, 1, 0, 0, 10800, 2000, 10, 2700, 0, 50, 150, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 25],
	"normal":
	[
		1,
		30,
		2,
		2,
		1,
		2,
		1800,
		2700,
		4050,
		4000,
		25,
		1350,  # Row 242 (Michael, N3): 0-90 s after each wave (was 300).
		8100,  # AI1: the all-in 3 min earlier (was 10800); row 242 kept it (N1 dropped).
		25,
		350,
		0,
		0,
		30,
		1,
		50,
		400,
		40,
		4,
		0,
		8,
		100
	],
	"hard":
	[
		2,
		15,
		2,
		2,
		2,
		3,
		1350,
		1800,
		4500,  # AI2d: Hard waits for a bigger army (was 3600).
		7000,  # AI2d (was 5000).
		30,
		150,
		8100,  # Row 143: as Normal; at 7200 Hard spent its army first (AI1 had 9900 -> 7200).
		50,
		300,
		30,
		1,
		60,
		1,
		70,
		250,
		50,
		3,
		1,
		12,
		100
	],
}


func test_each_level_file_has_the_numbers_of_the_adr(
	level: String, _test_parameters := _levels()
) -> void:
	var def: AiDifficultyDef = Rig.level_of(level)
	assert_object(def).is_not_null()
	assert_str(String(def.id)).is_equal(level)
	var found: Array = []
	for field: String in _LEVEL_FIELDS:
		found.append(def.get(field))
	assert_array(found).is_equal(_LEVELS[level])


## No level earns more than a player (ADR 0030 section 8); Easy earns less (its note, row 276).
func test_easy_never_uses_the_strike_and_no_level_gets_a_money_bonus() -> void:
	assert_array([Rig.level_of("easy").uses_strike, Rig.level_of("normal").uses_strike]).is_equal(
		[0, 1]
	)
	(
		assert_array(Rig.LEVELS.map(func(l: String) -> int: return Rig.level_of(l).income_percent))
		. is_equal([25, 100, 100])
	)


func test_the_script_defaults_of_a_level_are_normals_file() -> void:
	var skip: Array[String] = []
	skip.assign(_OFF_BY_DEFAULT.keys())
	skip.append_array(_NORMAL_TUNED.keys())
	var fresh: AiDifficultyDef = AiDifficultyDef.new()
	_assert_defaults_equal(fresh, Rig.level_of("normal"), skip)
	for field: String in _NORMAL_TUNED:
		assert_int(fresh.get(field)).is_equal(_NORMAL_TUNED[field])


func test_the_off_by_default_fields_default_off_and_normals_file_turns_them_on() -> void:
	var fresh: AiDifficultyDef = AiDifficultyDef.new()
	for field: String in _OFF_BY_DEFAULT:
		assert_int(fresh.get(field)).is_equal(_OFF_BY_DEFAULT[field])
		var level: String = "hard" if field in _HARD_ONLY else "normal"
		(
			assert_bool(Rig.level_of(level).get(field) != _OFF_BY_DEFAULT[field])
			. override_failure_message("%s's %s equals its default" % [level, field])
			. is_true()
		)


func test_the_script_defaults_of_an_opponent_def_are_the_fossil_file() -> void:
	# The air and tech fields default off (P250), so the frozen `perf_ai` files play as before.
	var skip: Array[String] = ["id", "build_orders"]
	skip.append_array(_AIR_FIELDS)
	skip.append("mine_layer_type")  # Off by default (P295), like the air types.
	skip.append("mine_scout_reach_percent")
	skip.append("drone_type")  # Off by default (row 218), like the minelayer.
	skip.append("stall_window_ticks")  # Off by default (P555b), so the frozen files play as before.
	_assert_defaults_equal(OpponentDef.new(), Rig.def_of("fossil"), skip)
	assert_int(OpponentDef.new().stall_window_ticks).is_equal(0)
	for faction: String in Rig.FACTIONS:
		assert_int(Rig.def_of(faction).stall_window_ticks).is_greater(0)
	assert_str(String(OpponentDef.new().mine_layer_type)).is_empty()
	var fresh: OpponentDef = OpponentDef.new()
	assert_array([fresh.aa_type, fresh.fighter_type, fresh.bomber_type]).is_equal([&"", &"", &""])
	assert_array(Array(fresh.air_weights)).is_equal([0, 0, 0, 0, 0, 0])
	assert_int(fresh.fighter_seen_weight).is_equal(0)
	for faction: String in Rig.FACTIONS:
		assert_bool(Rig.def_of(faction).aa_type != &"").is_true()


func test_the_opponent_files_hold_the_numbers_of_the_adr(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	assert_str(String(def.id)).is_equal("opponent_" + faction)
	assert_array([def.think_period, def.think_tick]).is_equal([5, 6])
	(
		assert_array(
			[
				def.power_margin,
				def.staging_offset_tiles,
				def.unseen_hit_shift_tiles,
				def.sector_tiles,
				def.sectors_max,
				def.squads_max,
				def.place_tries_per_think,
				def.target_tests_max,
				def.goal_keys_max,
				def.spiral_slots,
				def.strike_min_value
			]
		)
		. is_equal([20, 6, 4, 8, 64, 4, 8, 512, 4, 64, 3000])
	)


func test_the_radar_bonus_is_the_renew_files_only() -> void:
	# P576b: the Dusk Array's bonus is one radar building's cost; the Deep Bore's def has none.
	assert_int(OpponentDef.new().strike_radar_bonus).is_equal(0)
	assert_int(Rig.def_of("fossil").strike_radar_bonus).is_equal(0)
	assert_int(Rig.def_of("renew").strike_radar_bonus).is_equal(800)


func test_the_ignored_inherited_fields_are_at_their_script_defaults(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	var base: AiDef = AiDef.new()
	assert_array(def.build_order).is_equal(base.build_order)
	assert_array([def.place_tries, def.harvesters_wanted, def.guard_offset_tiles]).is_equal(
		[base.place_tries, base.harvesters_wanted, base.guard_offset_tiles]
	)


func test_every_type_of_the_def_is_a_type_of_its_faction_and_of_the_frozen_arena(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	var own: Array[StringName] = _ids_of(load(FACTION_PATHS[faction]) as FactionDef)
	var other: Array[StringName] = _ids_of(
		load(FACTION_PATHS["renew" if faction == "fossil" else "fossil"]) as FactionDef
	)
	for id: StringName in _all_types(def):
		assert_array(own).override_failure_message(String(id)).contains([id])
		assert_array(other).not_contains([id])
		var unit: UnitDef = load(UNIT_DIR + String(id) + ".tres") as UnitDef
		assert_str(String(unit.faction)).is_equal(faction)
		assert_bool(FileAccess.file_exists(FROZEN_UNIT_DIR + String(id) + ".tres")).is_true()


func test_the_role_types_are_of_the_right_kind(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	assert_int(_building(def.hq_type).produces).is_equal(World.Tab.STRUCTURES)
	assert_int(_unit(def.harvester_type).harvest_capacity).is_greater(0)
	var units: Array[StringName] = [def.scout_type, def.anti_infantry_type, def.tank_type]
	units.append_array(def.anti_vehicle_types)
	units.append(def.artillery_type)
	for id: StringName in units:
		assert_int(_unit(id).tab).is_in([World.Tab.INFANTRY, World.Tab.VEHICLES])
		assert_object(_unit(id).weapon).override_failure_message(String(id)).is_not_null()
	for id: StringName in [def.defence_type, def.strike_type]:
		assert_int(_unit(id).tab).is_equal(World.Tab.STRUCTURES)
	assert_int(_building(def.strike_type).strike_kind).is_greater(0)
	assert_object(_building(def.defence_type).weapon).is_not_null()


func test_each_tier_has_one_build_order_buildable_in_order(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	assert_int(def.build_orders.size()).is_equal(OpponentDef.TIERS)
	for tier: int in OpponentDef.TIERS:
		var order: AiBuildOrderDef = def.build_orders[tier]
		assert_int(order.tier).is_equal(tier)
		assert_str(String(order.id)).is_equal("%s_%s" % [faction, TIER_NAMES[tier]])
		assert_array(order.steps).is_not_empty()
		var earlier: Array[StringName] = [def.hq_type]
		for id: StringName in order.steps:
			var unit: UnitDef = _unit(id)
			assert_int(unit.tab).is_equal(World.Tab.STRUCTURES)
			assert_int(unit.cost).is_greater(0)
			var needs: StringName = unit.requires.type_id if unit.requires != null else &""
			(
				assert_bool(unit.requires == null or earlier.has(needs))
				. override_failure_message("%s needs %s before it" % [id, needs])
				. is_true()
			)
			earlier.append(id)


func test_only_the_strong_tier_has_the_strike_and_only_the_weak_tier_has_no_radar(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	var radar: StringName = _unit(def.strike_type).requires.type_id
	var weak: Array[StringName] = def.build_orders[0].steps
	assert_array(weak).not_contains([def.strike_type, radar])
	assert_int(def.role_weight(0, OpponentDef.Role.ARTILLERY)).is_equal(0)
	# The artillery needs the radar, so a tier that builds it may draw it.
	assert_str(String(_unit(def.artillery_type).requires.type_id)).is_equal(String(radar))
	# P192b: the standard tier keeps the radar (the artillery needs it) but drops the strike
	# building, 2500 credits fired about 0.1 times a match; the strong tier keeps both.
	for tier: int in [1, 2]:
		var steps: Array[StringName] = def.build_orders[tier].steps
		assert_array(steps).contains([radar])
		assert_int(steps.count(def.strike_type)).is_equal(1 if tier == 2 else 0)
		assert_int(def.role_weight(tier, OpponentDef.Role.ARTILLERY)).is_greater(0)


## AI2c: the strong tier opens as the standard tier does (barracks before the factory), so Hard has
## a unit producer from the start; its second refinery and the strike come after that opening.
func test_the_strong_tier_opens_as_the_standard_tier_then_adds_the_second_refinery(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	var standard: Array[StringName] = def.build_orders[1].steps
	var strong: Array[StringName] = def.build_orders[2].steps
	var factory: StringName = &"vehicle_factory" if faction == "fossil" else &"renew_factory"
	var opening: int = standard.find(factory) + 1
	assert_array(strong.slice(0, opening)).is_equal(standard.slice(0, opening))
	var barracks: StringName = &"barracks" if faction == "fossil" else &"renew_barracks"
	assert_int(strong.find(barracks)).is_less(strong.find(factory))
	var refinery: StringName = &"refinery" if faction == "fossil" else &"renew_refinery"
	assert_int(strong.rfind(refinery)).is_greater(strong.find(factory))
	assert_int(def.build_orders[1].steps.count(refinery)).is_equal(1)
	assert_int(def.build_orders[2].steps.count(refinery)).is_equal(2)
	assert_int(def.build_orders[0].steps.count(refinery)).is_equal(1)


func test_every_role_with_weight_has_its_producer_and_requirement_in_the_tiers_steps(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	var roles: Dictionary[int, Array] = {
		OpponentDef.Role.ANTI_INFANTRY: [def.anti_infantry_type],
		OpponentDef.Role.ANTI_VEHICLE: def.anti_vehicle_types,
		OpponentDef.Role.TANK: [def.tank_type],
		OpponentDef.Role.ARTILLERY: [def.artillery_type],
	}
	for tier: int in OpponentDef.TIERS:
		var built: Array[StringName] = [def.hq_type]
		built.append_array(def.build_orders[tier].steps)
		for role: int in roles:
			if def.role_weight(tier, role) == 0:
				continue
			for id: StringName in roles[role]:
				var unit: UnitDef = _unit(id)
				var producer: bool = false
				for step: StringName in built:
					if _building(step).produces == unit.tab:
						producer = true
				(
					assert_bool(producer)
					. override_failure_message("tier %d: no producer of %s" % [tier, id])
					. is_true()
				)
				if unit.requires != null:
					(
						assert_array(built)
						. override_failure_message(
							"tier %d: %s needs %s" % [tier, id, unit.requires.type_id]
						)
						. contains([unit.requires.type_id])
					)


func test_a_build_order_def_has_empty_defaults_unlike_the_other_defs() -> void:
	var order: AiBuildOrderDef = AiBuildOrderDef.new()
	assert_str(String(order.id)).is_empty()
	assert_int(order.tier).is_equal(0)
	assert_array(order.steps).is_empty()


func test_the_role_weights_cover_every_tier_and_role_and_each_tier_draws_something(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	assert_int(def.role_weights.size()).is_equal(OpponentDef.TIERS * OpponentDef.ROLES)
	for tier: int in OpponentDef.TIERS:
		var total: int = 0
		for role: int in OpponentDef.ROLES:
			assert_int(def.role_weight(tier, role)).is_greater_equal(0)
			total += def.role_weight(tier, role)
		assert_int(total).is_greater(0)
	assert_int(def.role_weight(3, 0)).is_equal(0)
	assert_int(def.role_weight(0, 4)).is_equal(0)


func test_the_numbers_fit_the_rules_and_the_footprints(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	var rules: RulesDef = load("res://data/rules.tres") as RulesDef
	assert_int(def.queue_target).is_between(1, rules.queue_slots)
	assert_int(def.squads_max).is_greater(0)
	assert_int(def.sectors_max).is_greater(0)
	assert_int(def.place_tries_per_think).is_greater(0)
	assert_int(def.spiral_slots).is_greater_equal(def.place_tries_per_think)
	var widest: int = 0
	for id: StringName in _all_types(def):
		var unit: UnitDef = _unit(id)
		if unit is BuildingDef:
			var building: BuildingDef = unit as BuildingDef
			widest = maxi(widest, maxi(building.footprint.x, building.footprint.y))
	assert_int(def.place_stride_tiles).is_greater_equal(widest + 1)


func test_players_1_to_4_think_on_residues_0_to_3_and_never_on_a_checkpoint_tick(
	faction: String, _test_parameters := _factions()
) -> void:
	var def: OpponentDef = Rig.def_of(faction)
	assert_int(Replay.CHECKPOINT_PERIOD % def.think_period).is_equal(0)
	for player: int in [1, 2, 3, 4]:
		var ai: OpponentAi = Rig.opponent(faction, "normal", player)
		for tick: int in 30:
			if (tick + ai.think_offset) % ai.think_period == 0:
				assert_int(tick % 5).is_equal(player - 1)
				assert_int(tick % Replay.CHECKPOINT_PERIOD).is_not_equal(
					Replay.CHECKPOINT_PERIOD - 1
				)


func _levels() -> Array[Array]:
	return [["easy"], ["normal"], ["hard"]]


func _factions() -> Array[Array]:
	return [["fossil"], ["renew"]]


## Every property the script declares equals between `fresh` and `loaded`, but those in `skip`.
func _assert_defaults_equal(fresh: Resource, loaded: Resource, skip: Array[String]) -> void:
	var checked: int = 0
	for property: Dictionary in fresh.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var name: String = property["name"]
		if skip.has(name):
			continue
		checked += 1
		(
			assert_bool(fresh.get(name) == loaded.get(name))
			. override_failure_message("default of %s differs from the file" % name)
			. is_true()
		)
	assert_int(checked).is_greater(10)


func _all_types(def: OpponentDef) -> Array[StringName]:
	var ids: Array[StringName] = [
		def.hq_type,
		def.harvester_type,
		def.scout_type,
		def.anti_infantry_type,
		def.tank_type,
		def.artillery_type,
		def.defence_type,
		def.strike_type
	]
	ids.append_array(def.anti_vehicle_types)
	ids.append_array(def.hold_types)
	for order: AiBuildOrderDef in def.build_orders:
		ids.append_array(order.steps)
	return ids


func _unit(id: StringName) -> UnitDef:
	var unit: UnitDef = load(UNIT_DIR + String(id) + ".tres") as UnitDef
	assert_object(unit).override_failure_message("no type " + String(id)).is_not_null()
	return unit


func _building(id: StringName) -> BuildingDef:
	return _unit(id) as BuildingDef


func _ids_of(faction: FactionDef) -> Array[StringName]:
	var ids: Array[StringName] = []
	for unit: UnitDef in faction.roster:
		ids.append(unit.type_id)
	return ids


func test_only_easy_caps_the_value_of_a_wave() -> void:
	assert_int(AiDifficultyDef.new().wave_max_value).is_equal(0)
	(
		assert_array(
			["easy", "normal", "hard"].map(
				func(l: String) -> int: return Rig.level_of(l).wave_max_value
			)
		)
		. is_equal([2500, 0, 0])
	)  # Row 268: 5000 before.
