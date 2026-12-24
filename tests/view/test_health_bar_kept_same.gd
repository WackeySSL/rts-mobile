extends GdUnitTestSuite
## Row 274, part 4: `HealthBarLayer` keeps the rects of a bar whose unit stands still and that shows
## what it showed, moves those of one whose unit moved, and looks for glyphs on the buildings alone.
## The plan must be byte for byte the one that is made anew in every frame
## (`tests/support/replanned_bars.gd`): both layers plan each perf arena's fight, four frames to a
## tick, while the view zooms, pans and is resized, the selection comes and goes, fog, palette and
## reduced effects switch, buildings are hurt, mended, blacked out and short of power, units die and
## spawn, a squad boards and comes back, and a new match starts. The work saved is pinned in counts.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const ReplannedBars: GDScript = preload("res://tests/support/replanned_bars.gd")
const HillMatch: GDScript = preload("res://tests/support/hill_match.gd")
const TICKS: int = 450
const FRAMES: int = 4
const FRAME_S: float = 1.0 / 60.0
const SHARED: Array[StringName] = [
	&"runner",
	&"air_layer",
	&"unit_layer",
	&"building_layer",
	&"life",
	&"edge_color",
	&"own_color",
	&"enemy_color",
	&"frame_color",
	&"glyph_color",
	&"low_power_color",
	&"mend_color",
	&"pip_color",
	&"pip_track_color",
	&"tick_fill_color",
	&"tick_track_color",
]

var _arena: Node2D = null
var _calls: Array[String] = []
var _now: Array[int] = [1000]
var _bars: HealthBarLayer = null
var _old: HealthBarLayer = null
var _aboard: Array[int] = []  ## A squad that left the rows: id, owner, type, hp, x, y.
var _seen: Dictionary[String, int] = {
	"bars": 0,
	"glyphs": 0,
	"wrenches": 0,
	"pips": 0,
	"death frames": 0,
	"death bars": 0,
	"death kept": 0,
	"rows": 0
}
var _ids: PackedInt32Array = PackedInt32Array()  ## The unit ids of the last frame.
var _data: LifeSettings = load("res://data/life_settings.tres")  ## The one the arenas share.


func after_test() -> void:
	if is_instance_valid(_old):
		_old.free()
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_data.reduced = false
	CommandQueue.clear()


func test_the_air_arena_plans_the_same_bars() -> void:
	_fight(PerfHud.ARENA_AIR, 0.4, 0.4)
	assert_int(_seen["pips"]).is_greater(0)
	assert_bool(_arena.world_sort.relief.flat()).is_true()  # The one flat map here.


func test_the_bases_arena_plans_the_same_bars() -> void:
	_fight(PerfHud.ARENA_BASES, 0.6, 0.8)
	assert_int(_seen["wrenches"]).is_greater(0)


func test_the_support_arena_plans_the_same_bars() -> void:
	_fight(PerfHud.ARENA_SUPPORT, 0.55, 0.8)


func test_the_ai_arena_plans_the_same_bars() -> void:
	_fight(PerfHud.ARENA_AI_4B, 0.5, 1.0)


func test_what_every_bar_is_made_with_makes_them_all_anew() -> void:
	_open(PerfHud.ARENA_BASES)
	_arena._select_own_units()
	_frame("first")
	var first: int = _bars.bars_kept
	_frame("again")
	var each: int = _bars.bars_kept - first  # Every bar of a unit that stands still.
	assert_int(each).is_greater(20)
	for change: Callable in [
		func() -> void: _arena.camera.zoom *= 1.25,
		func() -> void: _set_both(&"_dp_px", _bars._dp_px * 1.5),
		func() -> void: _set_both(&"own_color", Color.BLUE),
		func() -> void: _set_both(&"tick_track_color", Color.RED),
		func() -> void: _set_both(&"life", _with_lines()),
		func() -> void: _arena.world_sort.set_relief(ReliefField.new()),
	]:
		change.call()
		var before: int = _bars.bars_kept
		_frame("changed")
		assert_int(_bars.bars_kept).is_equal(before)
		_frame("and again")
		assert_int(_bars.bars_kept).is_equal(before + each)


## Row 283: the bars take the rigs' places only when these are of this very frame: not when the bars
## are planned first, and not when the relief changed after the units' pass.
func test_bars_planned_out_of_step_with_the_rigs_work_out_their_own_places() -> void:
	_open(PerfHud.ARENA_BASES)
	var runner: MatchRunner = _arena.runner
	_select(runner.snapshot.unit_id)
	for tick: int in 20:
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		runner._micro_ticks = 0
		assert_bool(_frame("tick %d" % tick)).is_true()
	var before: int = _bars.bars_projected
	runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK / 2
	_bars._plan()  # Half a tick on, and the units have not had their pass.
	_old._plan()
	assert_bool(_plan_of(_bars) == _plan_of(_old)).is_true()
	assert_int(_bars.bars_projected - before).is_greater(20)
	assert_bool(_frame("in step again")).is_true()
	_arena.world_sort.set_relief(HillMatch.all_high(runner.snapshot))
	_bars._plan()
	_old._plan()
	assert_bool(_plan_of(_bars) == _plan_of(_old)).is_true()


## A real map: tanks on a plateau, on a ramp and below stand and keep their bars, one drives up a
## ramp, stops and drives on, and the relief itself changes under them all.
func test_bars_on_high_ground_stay_where_a_new_plan_puts_them() -> void:
	var lifts: Array[int] = _climb(HillMatch.HIGHLAND)
	assert_bool(lifts.has(0) and lifts.has(Relief.LIFT_PX)).is_true()
	assert_int(lifts.size()).is_greater(5)  # The driver's way up the slope.


func test_bars_on_kestrel_flats_stay_where_a_new_plan_puts_them() -> void:
	assert_array(_climb(HillMatch.KESTREL)).is_equal([0])


## The lifts the driving tank had on the way.
func _climb(scenario: String) -> Array[int]:
	_open(PerfHud.ARENA_UNITS, load(scenario) as ScenarioDef)
	var runner: MatchRunner = _arena.runner
	var hill: HillMatch = HillMatch.new(runner)
	var lifts: Dictionary[int, bool] = {}
	var kept: PackedInt32Array = PackedInt32Array()
	for tick: int in 240:
		match tick:
			5:
				_select(runner.snapshot.unit_id)
			20:
				hill.drive_to_slope()
			120:
				hill.drive_to_top()
			200:
				_arena.world_sort.set_relief(ReliefField.new())
			210:
				_arena.world_sort.set_relief(HillMatch.all_high(runner.snapshot))
			220:
				_arena.world_sort.set_relief(HillMatch.own_field(runner.snapshot))
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		for frame: int in FRAMES:
			runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
			var before: int = _bars.bars_kept
			if not _frame("hill tick %d frame %d" % [tick, frame]):
				return []
			kept.append(_bars.bars_kept - before)
			if tick < 200:
				var row: int = runner.snapshot.index_of(hill.ids[3])
				lifts[(_arena.unit_layer.rig(row) as UnitRig).lift] = true
	assert_bool(hill.on_top(runner.snapshot)).is_true()
	assert_int(kept[199 * FRAMES]).is_equal(_bars._bar_count)  # All stand: all are kept.
	for tick: int in [200, 210, 220]:  # A new relief makes them all anew, once.
		assert_int(kept[tick * FRAMES]).is_equal(0)
		assert_int(kept[tick * FRAMES + 1]).is_equal(_bars._bar_count)
	return lifts.keys()


func _with_lines() -> LifeSettings:
	var life: LifeSettings = _data.duplicate() as LifeSettings
	life.building_stage_percent = PackedInt32Array([80, 20])
	return life


func _set_both(property: StringName, value: Variant) -> void:
	_bars.set(property, value)
	_old.set(property, value)


func _open(kind: String, scenario: ScenarioDef = null) -> void:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	if scenario != null:
		_arena.scenario = scenario
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	add_child(_arena)
	_arena.runner.paused = true
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	_arena.unit_layer.clock = func() -> int: return _now[0]
	assert_bool(_arena.world_sort.relief.flat()).is_equal(kind == PerfHud.ARENA_AIR)
	_bars = _arena.bar_layer
	_old = ReplannedBars.new()
	for property: StringName in SHARED:
		_old.set(property, _bars.get(property))
	add_child(_old)
	_old.set_process(false)
	_bars.set_process(false)


## Plays arena `kind`: at least the part `least` of its bars was kept whole, and the glyph passes
## read at most `most` rows for each row of the arena (two or more whole walks before).
func _fight(kind: String, least: float, most: float) -> void:
	for key: String in _seen:
		_seen[key] = 0
	_open(kind)
	var runner: MatchRunner = _arena.runner
	_select(runner.snapshot.unit_id)
	for tick: int in TICKS:
		_disturb(tick, runner)
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		_starve(tick, runner.snapshot)
		for frame: int in FRAMES:
			runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK * frame / FRAMES
			if not _frame("%s tick %d frame %d" % [kind, tick, frame]):
				return
	print(
		(
			"BARS KEPT %s: %d of %d, glyph rows read %d for %d rows"
			% [kind, _bars.bars_kept, _seen["bars"], _bars.glyph_visits, _seen["rows"]]
		)
	)
	assert_float(float(_bars.bars_kept) / float(_seen["bars"])).is_greater(least)
	var deaths: Array = [_seen["death frames"], _seen["death kept"], _seen["death bars"]]
	print("BARS KEPT %s when units died: %d frames, %d of %d" % ([kind] + deaths))
	assert_int(deaths[0]).is_greater(3)
	var made: int = _seen["bars"] - _bars.bars_kept
	print("BARS PROJECTED %s: %d of %d made" % [kind, _bars.bars_projected, made])
	# The others stand where their rigs do (row 283); flyers and units on high ground do not.
	assert_float(float(_bars.bars_projected) / float(made)).is_less(0.45)
	assert_float(float(deaths[1]) / float(deaths[2])).is_greater(least * 0.8)  # Not half of it.
	assert_int(_seen["glyphs"]).is_greater(0)
	assert_float(float(_bars.glyph_visits) / float(_seen["rows"])).is_less(most)


## A frame of the layers and both plans; false when they differ.
func _frame(why: String) -> bool:
	_now[0] += 16
	_arena.unit_layer._process(FRAME_S)
	_arena.air_layer._process(FRAME_S)
	_arena.building_layer._process(FRAME_S)
	_arena.wall_layer._process(FRAME_S)  # After the units, as in the scene: a new match's relief.
	var ids: PackedInt32Array = _arena.runner.snapshot.unit_id
	var died: bool = not RowDrops.gone(_ids, ids).is_empty()  # Units died and none came.
	_ids = ids
	var kept: int = _bars.bars_kept
	_bars._plan()
	_old._plan()
	if died:
		_seen["death frames"] += 1
		_seen["death bars"] += _bars._bar_count
		_seen["death kept"] += _bars.bars_kept - kept
	_seen["rows"] += _arena.runner.snapshot.unit_id.size()
	_seen["bars"] += _bars._bar_count
	_seen["glyphs"] += _bars._glyphs
	_seen["wrenches"] += _bars._glyphs - _bars._power_glyphs
	_seen["pips"] += _bars._pips
	var same: bool = _plan_of(_bars) == _plan_of(_old)
	assert_bool(same).override_failure_message(why + ": the plan differs").is_true()
	return same


## The whole plan of `layer`, as bytes.
func _plan_of(layer: HealthBarLayer) -> PackedByteArray:
	var all: Array = [layer._rects, layer._bar_count, layer._frames, layer._frame_first]
	all.append(layer._geometry.slice(0, layer._rects * 4))
	all.append(layer._colors.slice(0, layer._rects))
	all.append(layer._bars.slice(0, layer._bar_count))
	all.append(layer._bar_first.slice(0, layer._bar_count + 1))
	all.append_array([layer._glyphs, layer._offline_glyphs, layer._power_glyphs, layer._glyph_side])
	all.append(layer._glyph_at.slice(0, layer._glyphs * 2))
	all.append_array([layer._pips, layer._pip_first, layer._pip_side])
	all.append(layer._pip_at.slice(0, layer._pips * 2))
	all.append(layer._pip_full.slice(0, layer._pips))
	return var_to_bytes(all)


func _select(ids: PackedInt32Array) -> void:
	_arena.unit_layer.set_selected(ids)
	_arena.air_layer.set_selected(ids)
	_arena.building_layer.set_selected(ids)


func _reveal(on: bool) -> void:
	for layer: Node in [_arena.unit_layer, _arena.air_layer, _arena.building_layer]:
		layer.set(&"reveal_enemies", on)


## What changes under the bars on the way.
func _disturb(tick: int, runner: MatchRunner) -> void:
	var camera: RtsCamera = _arena.camera
	var world: World = runner.world
	if tick % 5 == 0:  # Hurt one, mend another.
		var hurt: int = (tick * 13) % world.hp.size()
		var mended: int = (tick * 7) % world.hp.size()
		world.hp[hurt] = maxi(world.hp[hurt] - 60, 1)
		world.hp[mended] = world.type_max_hp[world.type_index[mended]]
	match tick:
		20, 300:
			camera.zoom *= 1.5
		30:
			camera.position += Vector2(300.0, -200.0)
		40:
			_select(PackedInt32Array())
		70:
			_select(runner.snapshot.unit_id)
		80:
			_set_both(&"_dp_px", _bars._dp_px * 1.5)
		100, 220:
			_reveal(false)
		160, 240:
			_reveal(true)
		180:
			_data.reduced = true
			_set_both(&"enemy_color", Color.PURPLE)
		200:
			_data.reduced = false
		250:
			for row: int in world.unit_id.size():
				if world.type_foot_w[world.type_index[row]] > 0:
					world.cargo[row] = 1  # The repair switch.
		320:
			var row: int = 0
			while world.type_foot_w[world.type_index[row]] > 0:
				row += 1
			_aboard = [world.unit_id[row], world.owner[row], world.type_index[row], world.hp[row]]
			_aboard.append_array([world.pos_x[row], world.pos_y[row]])
			world.hp[row] = 0
		330:  # Several in one tick, with and without a bar behind them.
			for row: int in [1, 9, 10, world.unit_id.size() - 1]:
				if world.type_foot_w[world.type_index[row]] == 0:
					world.hp[row] = 0
		340:
			var a: Array[int] = _aboard
			assert_int(world.insert_row(a[0], a[1], a[2], a[3], a[4], a[5])).is_greater_equal(0)
		360:
			_arena.world_sort.set_relief(HillMatch.all_high(runner.snapshot))
		380:
			_arena.world_sort.set_relief(HillMatch.own_field(runner.snapshot))
		400:
			runner.start()
			runner.paused = true
			_select(runner.snapshot.unit_id)


## A blackout of every third row and a shortage of power, on the published snapshot.
func _starve(tick: int, snap: MatchSnapshot) -> void:
	if tick >= 120 and tick < 150:
		for row: int in range(0, snap.offline_until.size(), 3):
			snap.offline_until[row] = snap.tick + 5
	if tick >= 140 and tick < 200:
		snap.power_used[1] = snap.power_made[1] + 10
