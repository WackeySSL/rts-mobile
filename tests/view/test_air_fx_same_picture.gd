extends GdUnitTestSuite
## Row 274 made `AirFx`'s tick cheaper: it walks lists of the rows an effect can play on instead of
## every row for each effect, takes the numbers of the settings once a match and keeps the idle
## cycles of the vehicles that are still there. The picture must be main's: each perf arena is
## played once with the functions as they were (`tests/support/old_air_fx/`) and once as they are,
## and after every tick every puff of every ring (style, spot, birth, frame, mirroring, seed, in
## order) and every planned quad is compared byte for byte. The arenas together have rows that die
## and spawn, damaged vehicles and buildings, repairs and strikes (a damaged site's silence is
## test_damage_fx.gd's). One is played under the fog, with reduced effects on for a while.
## The work is pinned in counts, never in time: the rows the ticks read, the reads of the settings
## and the idle cycles made.

const Old: GDScript = preload("res://tests/support/old_air_fx/old_air_fx.gd")
const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const TICKS: int = 900  ## The perf card's run.
const FRAME_S: float = 1.0 / 60.0

var _data: LifeSettings = load("res://data/life_settings.tres")  ## The one the arenas share.
var _arena: Node2D = null
var _calls: Array[String] = []
var _air: AirFx = null
## What the last played run held: rows of all its ticks, ticks whose rows changed, puffs born.
var _rows: int = 0
var _changes: int = 0
var _births: PackedInt32Array = PackedInt32Array()


func after_test() -> void:
	_close()
	_data.reduced = false
	CommandQueue.clear()


func test_the_air_arena_has_the_same_picture_for_less_work() -> void:
	_same(PerfHud.ARENA_AIR)
	assert_int(_births[0]).is_greater(200)  # The damaged vehicles.
	assert_int(_births[1]).is_greater(20)  # Hits on buildings.
	assert_int(_births[3]).is_greater(500)  # Muzzle smoke and exhaust.
	_cheap(1.1)


func test_the_bases_arena_under_fog_and_reduced_has_the_same_picture() -> void:
	_same(PerfHud.ARENA_BASES, true)
	assert_int(_births[0]).is_greater(100)
	assert_int(_births[1]).is_greater(0)
	_cheap(1.2)


func test_the_support_arena_has_the_same_picture() -> void:
	_same(PerfHud.ARENA_SUPPORT)
	assert_int(_births[4]).is_greater(0)  # Weld sparks.
	_cheap(1.4)


func test_the_ai_arena_has_the_same_picture() -> void:
	_same(PerfHud.ARENA_AI_4B)
	assert_int(_births[3]).is_greater(0)
	_cheap(1.3)


## The counts above see only what goes through `FxRows.walk`: no effect of a tick loops over the
## rows of the snapshot by itself. (`HitFx._sparks` may: a blackout strike's one record.)
func test_no_effect_loops_over_every_row_by_itself() -> void:
	for file: String in ["AirFx", "DamageFx", "PuffFx", "RepairFx", "CollapseFx"]:
		var code: String = FileAccess.get_file_as_string("res://game/view/%s.gd" % file)
		assert_int(code.length()).is_greater(1000)
		for loop: String in ["in ids.size()", "in snap.unit_count()", "in snap.unit_id"]:
			assert_bool(code.contains(loop)).override_failure_message(file + loop).is_false()


## Main's code read every row four times a tick and once more when the rows changed: at least
## 4.05 visits for each row of the arena. `most` bounds this arena's (measured 1.05 to 1.35).
func _cheap(most: float) -> void:
	var visits: float = float(_air._rows.visits) / float(_rows)
	print(
		(
			"AIR FX WORK %s: %.3f visits a row (%d rows, %d changes), %d reads, %d cycles"
			% [_arena.arena_kind, visits, _rows, _changes, _air._reads, _air.puffs().cycles_made]
		)
	)
	assert_float(visits).is_less(most)
	assert_int(_changes).is_greater(10)
	assert_int(_air._reads).is_equal(1)  # Once a match, not once a tick.
	# One for each vehicle that ever was, not one for every row at each death.
	assert_int(_air.puffs().cycles_made).is_less(200)


## Plays arena `kind` with main's functions, then with today's, and compares every tick.
func _same(kind: String, veiled: bool = false) -> void:
	var want: Array[PackedByteArray] = _play(kind, true, veiled)
	_close()
	var got: Array[PackedByteArray] = _play(kind, false, veiled)
	assert_int(got.size()).is_equal(TICKS)
	for tick: int in TICKS:
		if got[tick] != want[tick]:
			fail("%s: the picture of tick %d is not main's" % [kind, tick + 1])
			return


## The picture after each tick of a run.
func _play(kind: String, old: bool, veiled: bool) -> Array[PackedByteArray]:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = kind
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	add_child(_arena)
	_arena.wall_layer._process(FRAME_S)  # The match's relief: without it every map is flat.
	assert_bool(_arena.world_sort.relief.flat()).is_equal(kind == PerfHud.ARENA_AIR)
	var runner: MatchRunner = _arena.runner
	runner.paused = true
	runner._micro_ticks = MatchRunner.MICRO_TICKS_PER_TICK / 2
	_air = Old.take_over(_arena.life_fx, _arena.hud._x.probes) if old else _arena.life_fx.air
	if veiled:
		_arena.unit_layer.reveal_enemies = false
		_arena.building_layer.reveal_enemies = false
		_air.reveal_enemies = false
	_rows = 0
	_changes = 0
	_births = PackedInt32Array()
	_births.resize(_air._rings.size())
	var version: int = runner.snapshot.rows_version
	var pictures: Array[PackedByteArray] = []
	for tick: int in TICKS:
		_data.reduced = veiled and tick >= 500 and tick < 560
		runner.paused = false
		runner.run_ticks(1)
		runner.paused = true
		_arena.unit_layer._process(FRAME_S)
		_arena.building_layer._process(FRAME_S)
		_air._process(FRAME_S)
		_rows += runner.snapshot.unit_id.size()
		_changes += int(runner.snapshot.rows_version != version)
		version = runner.snapshot.rows_version
		pictures.append(_picture(LifeClock.tick_ms(runner.snapshot.tick)))
	return pictures


## Everything `_air` holds and draws now, as bytes.
func _picture(now_ms: float) -> PackedByteArray:
	var all: Array = [_air._head, _air._count, _air._quads, _air.damage().crater_count()]
	for step: int in _air._count:
		var at: int = (_air._head - _air._count + _air._size + step) % _air._size
		all.append_array([_air._born[at], _air._at[at], _air._kind[at], _air._seed[at]])
		all.append_array([_air._frame[at], _air._flip[at], _air._scale[at]])
	all.append(_air._quad_rect.slice(0, _air._quads * 4))
	all.append(_air._quad_frame.slice(0, _air._quads))
	all.append(_air._quad_alpha.slice(0, _air._quads))
	for index: int in _air._rings.size():
		var ring: FxRing = _air._rings[index]
		var quads: int = ring._quads
		all.append_array([ring._head, ring._count, quads])
		for step: int in ring._count:
			var at: int = ring._slot(step)
			all.append_array([ring._style[at], ring._at[at], ring._born[at]])
			all.append_array([ring._frame[at], ring._flip[at], ring._seed[at]])
			_births[index] += int(ring._born[at] == now_ms)
		all.append(ring._q_rect.slice(0, quads * 4))
		all.append(ring._q_kind.slice(0, quads))
		all.append(ring._q_frame.slice(0, quads))
		all.append(ring._q_flip.slice(0, quads))
		all.append(ring._q_alpha.slice(0, quads))
		all.append(ring._q_tint.slice(0, quads))
		all.append(ring._q_age.slice(0, quads))
	var drones: RepairFx = _air.repairs()
	all.append_array([drones._n, drones._quads])
	all.append(drones._q_body.slice(0, drones._quads))
	all.append(drones._q_alpha.slice(0, drones._quads))
	return var_to_bytes(all)


func _close() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_arena = null
