extends GdUnitTestSuite
## Row 211 PR B: `HealthBarLayer._plan` skips the rows no rule selects before any call and hoists
## what repeats, and `_draw` paints from the arrays. The plan (rects, colours, bars, frames, glyphs,
## pips) must be byte for byte the old planner's (`tests/support/old_health_bar_plan.gd`), on the
## perf arenas (units, bases with tankers and damaged buildings, air with a selected bomber) over
## a fight with units selected, hit and killed, and buildings chosen and damaged.

const Old: GDScript = preload("res://tests/support/old_health_bar_plan.gd")
const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")

var _arena: Node2D = null
var _calls: Array[String] = []
var _now: Array[int] = [1000]
var _seen: Dictionary = {"frames": 0, "pips": 0, "glyphs": 0, "docked": 0, "docked_bars": 0}


func after_test() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	CommandQueue.clear()


func _open(kind: String) -> HealthBarLayer:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	add_child(_arena)
	var runner: MatchRunner = _arena.runner
	runner.paused = true
	for node: Node in [
		_arena.unit_layer, _arena.air_layer, _arena.building_layer, _arena.bar_layer
	]:
		node.set_process(false)
	_arena.unit_layer.clock = func() -> int: return _now[0]
	var bars: HealthBarLayer = _arena.bar_layer
	bars.air_layer = _arena.air_layer  # The scene leaves it empty; a match scene sets it.
	var old: HealthBarLayer = Old.new()
	for property: StringName in [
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
		&"tick_track_color"
	]:
		old.set(property, bars.get(property))
	add_child(old)
	old.set_process(false)
	return old


func _same(old: HealthBarLayer, why: String) -> void:
	var bars: HealthBarLayer = _arena.bar_layer
	_arena.unit_layer._process(0.017)
	_arena.air_layer._process(0.017)
	_arena.building_layer._process(0.017)
	bars._plan()
	old._plan()
	var rects: int = bars._rects
	assert_int(old._rects).override_failure_message(why + ": rects").is_equal(rects)
	assert_int(old._bar_count).override_failure_message(why + ": bars").is_equal(bars._bar_count)
	var geometry: PackedByteArray = bars._geometry.slice(0, rects * 4).to_byte_array()
	(
		assert_bool(geometry == old._geometry.slice(0, rects * 4).to_byte_array())
		. override_failure_message(why + ": geometry")
		. is_true()
	)
	(
		assert_bool(
			(
				bars._colors.slice(0, rects).to_byte_array()
				== old._colors.slice(0, rects).to_byte_array()
			)
		)
		. override_failure_message(why + ": colours")
		. is_true()
	)
	(
		assert_array(bars._bar_first.slice(0, bars._bar_count + 1))
		. override_failure_message(why + ": bar_first")
		. is_equal(old._bar_first.slice(0, bars._bar_count + 1))
	)
	assert_array(bars._bars.slice(0, bars._bar_count)).is_equal(old._bars.slice(0, bars._bar_count))
	for pair: Array in [
		[bars._frames, old._frames], [bars._glyphs, old._glyphs], [bars._pips, old._pips]
	]:
		assert_int(pair[0]).override_failure_message(why + ": counts").is_equal(pair[1])
	(
		assert_bool(
			(
				bars._glyph_at.slice(0, bars._glyphs * 2).to_byte_array()
				== old._glyph_at.slice(0, old._glyphs * 2).to_byte_array()
			)
		)
		. is_true()
	)
	(
		assert_bool(
			(
				bars._pip_at.slice(0, bars._pips * 2).to_byte_array()
				== old._pip_at.slice(0, old._pips * 2).to_byte_array()
			)
		)
		. is_true()
	)


## Own units, then every unit of the snapshot in turn hurt: a hit shows a bar for 3 s, a building
## below its max hp shows one all the time.
func _fight(kind: String, ticks: int) -> int:
	var old: HealthBarLayer = _open(kind)
	var runner: MatchRunner = _arena.runner
	var drawn: int = 0
	var local: int = runner.scenario.local_player if runner.scenario != null else 1
	for tick: int in ticks:
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		_now[0] += 67
		var world: World = runner.world
		if tick % 7 == 0 and world.hp.size() > 0:
			var row: int = (tick * 13) % world.hp.size()
			world.hp[row] = maxi(world.hp[row] - 40, 1)
		if tick == 3 and kind == PerfHud.ARENA_AIR:
			print("TYPES ", world.type_ids)  # A bomber with a shot cap: ammo pips.
			for type: int in world.type_ids.size():
				if String(world.type_ids[type]).ends_with("_bomber"):
					world.add_unit(local, type, 20000, 20000)
					break
		if tick == 5:
			var own: PackedInt32Array = PackedInt32Array()
			var snap: MatchSnapshot = runner.snapshot
			for at: int in snap.unit_id.size():
				if snap.owner[at] == local and (at % 3 != 0 or at == snap.unit_id.size() - 1):
					own.append(snap.unit_id[at])
			_arena.unit_layer.set_selected(own)
			_arena.air_layer.set_selected(own)
			_arena.building_layer.set_selected(own)
		if tick == 240:  # The tankers reach their refineries: every own unit selected.
			var all: PackedInt32Array = PackedInt32Array()
			var now: MatchSnapshot = runner.snapshot
			for at: int in now.unit_id.size():
				if now.owner[at] == local:
					all.append(now.unit_id[at])
			_arena.unit_layer.set_selected(all)
		if tick == 40:
			_arena.unit_layer.set_selected(PackedInt32Array())  # Selection cleared.
		_same(old, "%s tick %d" % [kind, tick])
		drawn += _arena.bar_layer._bar_count
		_seen["frames"] += _arena.bar_layer._frames
		_seen["pips"] += _arena.bar_layer._pips
		_seen["glyphs"] += _arena.bar_layer._glyphs
		_seen["docked"] += _arena.unit_layer.docks.touched.count(1)
		for bar: int in _arena.bar_layer._bar_count:
			var row: int = _arena.bar_layer._bars[bar]
			var weights: PackedFloat64Array = _arena.unit_layer.docks._weight
			_seen["docked_bars"] += int(row < weights.size() and weights[row] > 0.0)
	return drawn


func test_the_units_arena_plans_the_same_bars() -> void:
	assert_int(_fight(PerfHud.ARENA_UNITS, 80)).is_greater(0)


func test_the_bases_arena_plans_the_same_bars_and_frames() -> void:
	assert_int(_fight(PerfHud.ARENA_BASES, 300)).is_greater(0)
	assert_int(_seen["frames"]).is_greater(0)  # A chosen building's frame.
	assert_int(_seen["docked"]).is_greater(0)  # Tanker rows ask the docks.
	assert_int(_seen["docked_bars"]).is_greater(0)  # A docked tanker's bar rides the dock offset.


func test_the_air_arena_plans_the_same_bars_and_pips() -> void:
	assert_int(_fight(PerfHud.ARENA_AIR, 60)).is_greater(0)
	assert_int(_seen["pips"]).is_greater(0)  # A selected bomber wears its pips.


func test_the_ai_arena_plans_the_same_bars() -> void:
	assert_int(_fight(PerfHud.ARENA_AI_4B, 80)).is_greater(0)
