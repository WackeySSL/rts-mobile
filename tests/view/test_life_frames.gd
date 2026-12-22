extends GdUnitTestSuite
## The recoil's cost (plan P136, ADR 0027 section 9): the functions that run every tick or every
## frame make no array and grow none, frames and shots leave no object behind, and the sprite
## writes of a big volley stay inside the budget (at most 60 a frame on average and 150 in any
## frame). The volley is the stress case: 40 heavy and 30 light tanks of one player all fire in one
## tick, three times 30 ticks apart, with four frames to a tick. P146's combined test measures the
## whole life layer on the base arena; this is the recoil's share.

const Buildings: GDScript = preload("res://tests/view/support/building_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const SourceScan: GDScript = preload("res://tests/view/support/source_scan.gd")
## Functions that run every tick or every frame, by file, and the calls that make or grow an array
## or a container, as test_effects_layer_frames.gd lists them.
const FRAME_PATH: Dictionary[String, Array] = {
	"res://game/view/RigLife.gd":
	[
		"follow",
		"count",
		"id_at",
		"age_at",
		"turret_offset",
		"hull_offset",
		"shot",
		"advance",
		"end",
		"sweep",
		"_slot_of",
		"_curve",
		"_quantised",
		"shake_offset",
		"look_side",
		"sweep_offset",
		"_forever",
		"idle_clock",
		"idle_step",
		"sweep_step",
		"note_shots",
		"travel_step",
		"walk_frame",
		"pose_step",
		"pose_idle",
	],
	"res://game/view/AirFx.gd":
	[
		"_process",
		"_draw",
		"_plan",
		"_on_ticked",
		"_add",
		"_empty",
		"_follow_match",
		"_read_life",
		"_read_numbers",
		"cycle",
		"phase_ms",
		"quad_rect",
		"quad_region",
		"_emit_ambient",
		"_stage_of",
		"add_crater_source",
		"end_crater_sources_on",
		"collapses",
		"_paint_coded",  # P771: the flames and glow, into the FxUber item.
		"coded_rect",
	],
	"res://game/view/FxUber.gd": ["_draw", "follow"],
	"res://game/view/FxRows.gd": ["walk"],  # Its `sync` makes the lists, when the rows change.
	# P148: the damage particles' ring and rules, and the ambient emitters beside them.
	"res://game/view/FxRing.gd":
	[
		"set_style",
		"size_to",
		"clear",
		"add",
		"compact",
		"plan",
		"_anim_frame",
		"draw",
		"quad_rect",
		"quad_region",
		"flip_grow",  # P764: read once a tick, a few numbers.
		"draw_coded",  # P771: the coded quads, every frame.
		"coded_rect",
		"quad_base",
		"coded_mode",
		"drawn_coded",
	],
	# P764: the flipbook rules the rings and AirFx plan with, each puff.
	"res://game/view/FxRegions.gd": ["once_frame", "anchor", "late_scale"],
	"res://game/view/DamageFx.gd":
	[
		"read",
		"emit",
		"_burn",
		"_drive",
		"_due",
		"_cloud",
		"_flame",
		"_on_grid",
		"_ticks",
		"_birth",
		"_style",
		"_glow",
		"add_crater",
		"add_crater_offsets",
		"end_craters",
		"end_craters_on",
		"_take_crater",
		"_craters",
		"_seen",
		"_make_craters_if_resized",
	],
	# P165: the collapse of a building, its sequence and its particles.
	"res://game/view/CollapseFx.gd":
	[
		"read",
		"end_all",
		"count",
		"start",
		"emit",
		"_split",
		"_trim",
		"_burn",
		"_dusts",
		"_chip",
		"_half",
		"_make_if_resized"
	],
	"res://game/view/BuildingCollapse.gd":
	[
		"adopt",
		"running",
		"count",
		"advance",
		"clear",
		"_play",
		"_step_due",
		"_sink",
		"_sink_steps",
		"_cut_body",
		"_cut_patch",
		"_drawn_bottom",
		"_make_if_resized",
		"_end",
		"_free",
		"_remove_shadow",
	],
	# P166: the hit feedback.
	"res://game/view/HitFx.gd": ["read", "emit", "_hit", "_died", "_unit"],
	# P149: the muzzle smoke and the exhaust puffs. `build` and `_sync_rows` run once a match or
	# when the rows change, and make their tables then, like DamageFx's `build`.
	"res://game/view/PuffFx.gd":
	[
		"read",
		"drop_all",
		"follow_reduced",
		"emit",
		"_muzzle",
		"_drive",
		"_sites",
		"_across",
	],
	# P281: the repair effects. `_sync_table` and `_size_drones` run once a match or when the pools'
	# size changes.
	"res://game/view/RepairFx.gd":
	[
		"read",
		"follow_reduced",
		"emit",
		"plan",
		"draw",
		"progress",
		"rotor_frame",
		"_record",
		"_weld",
		"_jitter",
		"_drone",
		"_compact_drones",
	],
	"res://game/view/GroundFx.gd":
	["_process", "_draw", "_plan", "_on_ticked", "_exit_puffs", "_add", "_empty", "quad_rect"],
	"res://game/view/StrikeFx.gd":
	[
		"_process",
		"_draw",
		"_on_ticked",
		"_add_strike",
		"_take_slot",
		"_radius_of",
		"_launch_point",
		"_plan",
		"_plan_launch",
		"_plan_fall",
		"_plan_settle",
		"_fall_below",
		"_follow_match",
		"_make_slots_if_resized",
		"_quad",
		"_empty",
		"quad_rect",
	],
	"res://game/view/StrikeNet.gd":
	[
		"clear",
		"plan",
		"count",
		"at",
		"scale_of",
		"alpha",
		"ring_alpha",
		"lattice_of",
		"draw",
		"_pass",
		"drawn_nets",
		"drawn_segments",
		"drawn_alpha",
		"drawn_edge_width",
		"drawn_light_width",
	],
	"res://game/view/SquadPoses.gd": ["begin", "step", "turn", "_resolve"],
	# P893a: the silhouettes' copy, a rig's lift and its memo, the relief's lookup.
	"res://game/view/RigSilhouette.gd": ["step", "_copy", "_hide"],
	"res://game/view/UnitRig.gd": ["lift_to", "lift_between"],
	"res://game/view/ReliefField.gd": ["lift_at", "lift_between"],
	"res://game/view/LifeClock.gd": ["ms", "tick_ms", "age_ms", "turned", "mix", "pick"],
	"res://game/view/TurretSight.gd": ["seen"],  # The SHOT kick test, moved from UnitLayer.
	"res://game/view/UnitLayer.gd":
	[
		"_on_ticked",
		"_shot_seen",
		"_kick_rigs",
		"_apply_kick",
		"_apply_idle",
		"_update_rigs",
		"_show_hull",
		"_write_damage",
	],
	# P161: `_queue_damage` (appends to the queue) and `_pool_rig` (erases from it) run on events,
	# not every frame, and are exempt like P159's `_queue_stage`.
	# P882: the projectile layer's frame (the plan, the per-frame kinds and the draw). `_grow` and
	# `_grow_weapons` run when a snapshot has more slots or weapons than before, not every frame.
	"res://game/view/ProjectileLayer.gd":
	[
		"_process",
		"_plan",
		"_plan_exhaust",
		"_nozzle_back",
		"_plan_trail",
		"_plan_shell",
		"_refresh_kinds",
		"_glided",
		"_draw",
		"paint_exhaust",
		"exhaust_count",
		"drawn_exhaust",
	],
	# P885b: the arc of a shot, per frame: its launch note, fraction, height, slope, tilt, shadow.
	"res://game/view/ProjectileArc.gd":
	[
		"refresh",
		"launch",
		"adopt",
		"flies",
		"peak",
		"fraction",
		"height",
		"rise_per_tick",
		"tilt",
		"shadow",
		"height_at",
	],
	# P883: the missiles' exhaust plan and its paint, per frame, into EffectsLayer's FxUber item.
	"res://game/view/ProjectileExhaust.gd":
	[
		"refresh",
		"begin",
		"tail_tiles",
		"rim_px",
		"add",
		"count",
		"drawn",
		"skip",
		"nozzle",
		"back_angle",
		"kind",
		"part_drawn",
		"part_code",
		"part_origin",
		"part_angle",
		"part_rect",
		"paint",
	],
	# P884: the missiles' smoke trail, spawned, planned and painted per frame (`ensure` runs when the
	# snapshot has more slots or the data longer rings, not every frame).
	"res://game/view/ProjectileTrail.gd":
	[
		"refresh",
		"begin",
		"has_trail",
		"emit",
		"_write",
		"plan",
		"_seen_by",
		"paint",
		"count",
		"drawn",
		"held",
		"points",
		"gap_px",
		"at",
		"side",
		"turn",
		"alpha",
		"region",
	],
	# P888: the flashes' coded quads, planned and painted per frame beside the exhaust.
	"res://game/view/FlashPlan.gd":
	[
		"begin",
		"add",
		"add_glow",
		"count",
		"drawn",
		"origin",
		"turn",
		"code",
		"rect",
		"skip",
		"paint",
	],
	# P886: the shells' streaks, planned per frame beside the exhaust and painted with it (or as
	# plain lines under reduced effects).
	"res://game/view/ShellStreak.gd":
	[
		"refresh",
		"begin",
		"add",
		"count",
		"drawn",
		"skip",
		"head",
		"back_angle",
		"length",
		"weapon",
		"part_drawn",
		"part_code",
		"part_rect",
		"paint",
		"paint_plain",
	],
	# P887: the falling bombs of EffectsLayer (its `_add_bomb` is in test_effects_layer_frames.gd).
	"res://game/view/BombFall.gd":
	[
		"kind_index",
		"set_slot",
		"begin",
		"plan",
		"draw",
		"count",
		"drawn",
		"release_px",
		"delay_ms",
	],
	"res://game/view/VehicleDamage.gd":
	["follow", "_place_loose", "_point", "apply", "cost", "stage_of"],
	"res://game/view/BuildingAnims.gd": ["phase_ms", "frame_at", "low_power"],
	# P797: the doors' frame. `dress` and `drop` run on a merge, not every frame.
	"res://game/view/BuildingDoors.gd":
	["exit_column", "open_frame", "play", "_after_open", "_inside_now", "_rest", "_show"],
	"res://game/view/BuildingLayer.gd":
	[
		"_on_ticked",
		"_shot_seen",
		"_kick_heads",
		"_sweep_heads",
		"_play_anims",
		"row_of",
		"_write_stages",
		"_refresh_shown",
	],
	# Row 211: the world voices of a tick and the frame's pump of the ones that wait.
	"res://game/view/audio/VoicePool.gd":
	[
		"begin_tick",
		"end_ticking",
		"pump",
		"play_world",
		"_start",
		"_start_held",
		"_start_waiting",
		"_oldest_held",
		"_roll_frame",
		"_frame_cap",
		"_pick_fresh_victim",
		"_claim",
	],
}
const ALLOCATING: Array[String] = [
	"Array(",
	".new(",
	".append",
	".push_back(",
	".resize(",
	".duplicate(",
	".map(",
	".filter(",
	"func(",
	"{",
	"[]",
	"= [",
	"([",
	", [",
	"return [",
	" in [",
	": Array",
	"Array[",
	'" % ',  # A string being formatted; the modulo of two numbers is no allocation.
	"str(",
	"String(",
]
## The two lines of `UnitLayer._update_rigs` that name an array type without making an array: local
## names for the layer's own arrays. They are taken out before the tokens are looked for, and the
## test checks that they are there, so nothing else is let through.
const ALIASES: Array[String] = [
	"var rigs: Array[Node2D] = _rigs",
	"var layers: Array[Sprite2D] = _layers",
]
const HEAVY_TANKS: int = 40
const LIGHT_TANKS: int = 30
const VOLLEYS: int = 3
const VOLLEY_TICKS: int = 30
const FRAMES_PER_TICK: int = 4
## The sprite writes of the three volleys, pinned: 830 for each, a heavy tank's Turret 10 and Hull 4
## and a light tank's Turret 9 (40 x 14 + 30 x 9, restated in Python from the curve at four frames
## to a tick), and the busiest frame, the first, when all 70 Turrets and 40 Hulls move.
const VOLLEY_WRITES: int = 2490
const BUSIEST_FRAME: int = 110

var _runner: MatchRunner
var _units: UnitLayer
var _buildings: BuildingLayer


func before_test() -> void:
	_runner = auto_free(Rig.runner())


func after_test() -> void:
	CommandQueue.clear()


func test_the_tick_and_frame_path_makes_no_array_and_grows_none() -> void:
	for path: String in FRAME_PATH:
		for func_name: String in FRAME_PATH[path]:
			var code: String = SourceScan.function(path, func_name)
			assert_int(code.count("\n")).override_failure_message(func_name).is_greater(2)
			if func_name == "_update_rigs":
				for alias: String in ALIASES:
					assert_bool(code.contains(alias)).override_failure_message(alias).is_true()
					code = code.replace(alias, "")
			for token: String in ALLOCATING:
				var note: String = (
					"%s %s makes an array or grows one with %s" % [path, func_name, token]
				)
				assert_bool(code.contains(token)).override_failure_message(note).is_false()


func test_shots_and_frames_leave_no_object_or_node_behind() -> void:
	_make_layers()
	var shooters: Array[int] = [Rig.LIGHT, Rig.HEAVY, Rig.REDOUBT]
	for index: int in 40:  # Warm up: the first frames may make the engine's own objects.
		_play_frame(index, shooters)
	var objects: int = roundi(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes: int = roundi(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for index: int in range(40, 640):  # Many shots, many kicks that start, run and end.
		_play_frame(index, shooters)
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(objects)
	assert_int(roundi(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))).is_equal(nodes)
	assert_int(_units.life_writes()).is_greater(0)  # The shots did kick.
	assert_int(_buildings.life_writes()).is_greater(0)


func test_a_new_match_empties_the_kick_tables_of_both_layers_at_the_first_tick() -> void:
	_make_layers()  # The tick's SHOT loop is shared (`RigLife.note_shots`): it follows the match.
	var shooters: Array[int] = [Rig.LIGHT, Rig.REDOUBT]
	_play_frame(0, shooters)
	assert_int(_units.kick_count()).is_greater(0)
	assert_int(_buildings.kick_count()).is_greater(0)
	_runner.start()  # Another match: the next tick, with no shot in it, empties both tables.
	Rig.deliver(_runner, PackedInt32Array(), 1)
	assert_int(_units.kick_count()).is_equal(0)
	assert_int(_buildings.kick_count()).is_equal(0)


func test_a_volley_of_seventy_tanks_stays_inside_the_sprite_write_budget() -> void:
	_runner = auto_free(Buildings.runner(_volley_scenario()))
	_make_layers()
	var snap: MatchSnapshot = _runner.snapshot
	assert_int(snap.unit_count()).is_equal(HEAVY_TANKS + LIGHT_TANKS)
	var total: int = 0
	var busiest: int = 0
	var frames: int = VOLLEYS * VOLLEY_TICKS * FRAMES_PER_TICK
	for frame: int in frames:
		var tick: int = 30 + frame / FRAMES_PER_TICK
		if frame % (VOLLEY_TICKS * FRAMES_PER_TICK) == 0:
			Rig.deliver(_runner, _volley(snap), tick)
		Rig.at(_runner, tick, float(frame % FRAMES_PER_TICK) / FRAMES_PER_TICK)
		var before: int = _units.life_writes()
		_units._process(0.0)
		var written: int = _units.life_writes() - before
		total += written
		busiest = maxi(busiest, written)
	assert_int(busiest).is_less_equal(150)
	assert_float(float(total) / frames).is_less_equal(60.0)
	assert_int(busiest).is_equal(BUSIEST_FRAME)
	assert_int(total).is_equal(VOLLEY_WRITES)
	assert_int(_units.kick_count()).is_equal(0)  # Every kick ended and was dropped.


## The runner's scenario with two big groups: 40 Derrick League heavy tanks and 30 light tanks.
func _volley_scenario() -> ScenarioDef:
	var heavy: SpawnDef = Buildings.spawn(1, "heavy_tank", 2, 2)
	heavy.count = HEAVY_TANKS
	heavy.columns = 8
	heavy.spacing = 1300
	var light: SpawnDef = Buildings.spawn(1, "light_tank", 2, 16)
	light.count = LIGHT_TANKS
	light.columns = 8
	light.spacing = 1300
	var spawns: Array[SpawnDef] = [heavy, light]
	return Buildings.scenario(spawns)


## One SHOT record per tank, each from its own place and straight east on the screen.
func _volley(snap: MatchSnapshot) -> PackedInt32Array:
	var events: PackedInt32Array = PackedInt32Array()
	for row: int in snap.unit_count():
		var from: Vector2i = Vector2i(snap.pos_x[row], snap.pos_y[row])
		var weapon: int = snap.type_weapon[snap.type_index[row]]
		events.append_array(
			PackedInt32Array(
				[
					World.Event.SHOT,
					snap.unit_id[row],
					from.x,
					from.y,
					0,
					weapon,
					from.x + Rig.EAST_ON_SCREEN.x,
					from.y + Rig.EAST_ON_SCREEN.y
				]
			)
		)
	return events


func _make_layers() -> void:
	var camera: RtsCamera = auto_free(RtsCamera.new())
	add_child(camera)
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.camera = camera
	_units.life = Rig.calmed(null)  # The recoil's share: the idle life has suites of its own.
	add_child(_units)
	_units.set_process(false)
	_units._process(0.0)
	_buildings = auto_free(BuildingLayer.new())
	_buildings.runner = _runner
	_buildings.life = Rig.calmed(null)
	add_child(_buildings)
	_buildings.set_process(false)
	_buildings._process(0.0)


## Frame `index` of a long play: a tick every 4 frames, every 10th frame a shot of each of
## `shooters`, straight east on the screen with the shooter's own weapon.
func _play_frame(index: int, shooters: Array[int]) -> void:
	var tick: int = 30 + index / FRAMES_PER_TICK
	if index % 10 == 0:
		for id: int in shooters:
			var snap: MatchSnapshot = _runner.snapshot
			var row: int = snap.index_of(id)
			var weapon: int = snap.type_weapon[snap.type_index[row]]
			var from: Vector2i = Rig.position_of(_runner, id)
			var aim: Vector2i = from + Rig.EAST_ON_SCREEN
			var events: PackedInt32Array = PackedInt32Array(
				[World.Event.SHOT, id, from.x, from.y, 0, weapon, aim.x, aim.y]
			)
			Rig.deliver(_runner, events, tick)
	Rig.at(_runner, tick, float(index % FRAMES_PER_TICK) / FRAMES_PER_TICK)
	_units._process(0.0)
	_buildings._process(0.0)
