extends "res://tests/ai/support/map_suite.gd"
## The stalled wave on Curlew Crags (plan row P555b): all three passes of the ridge are walled, so
## the target has no route and the sim leaves the wave's units idle where they stop. The AI sees
## that from the view alone (no progress over the window, the units idle), orders an attack on the
## nearest enemy building it sees, and goes back to the target once that building is gone, so the
## walls get shot and the wave reaches the enemy base. Both factions, in the base and the mirrored
## scenarios.

const STEM: String = "res://data/scenarios/skirmish_curlew_crags"
const SUFFIXES: Array[String] = ["", "_mirrored", "_fossil_mirror", "_renew_mirror"]
const START: Vector2i = Vector2i(24, 24)
const BLIND: Vector2i = Vector2i(18, 23)
## The scenarios where player 1 is the fossil side and the wave stays blind. In the cross scenario
## "" it no longer is (P812, exception 31). Probe (P812 tests pass, no scouts): in "" the AI sends
## the wave at about tick 3680 and the first of its 6 tanks reaches (22, 25), one tile north of
## the wall row 26, so the walls fall (14 -> 8 by tick 4738) from the tanks' own sight and fire; in
## the fossil mirror, whose ore is unchanged, no tank leaves the (24, 24) corner in 6000 ticks and
## 14 of 14 walls stand. So the cause is the wave's launch timing, i.e. the economy (kind-filtered
## harvest, 40 a cell, ADR 0061 sections 3 and 4) funds the wave earlier in the cross match; the
## wave's make-up is much the same (9 rifle squads, 6 heavy tanks, plus a rocket squad in "").
## The ore step, isolated on seed 5 (one factor at a time): the launch needs the kind filter and the
## doubled stock together. Without the filter, or with start, cap and regrow all back at 20/20/1,
## no tank reaches row 25 in 6000 ticks; start and cap back together delay it to tick 4671; any
## one step back alone changes nothing. Expected under ADR 0061 sections 3 and 4, not a bug.
const BLIND_SUFFIXES: Array[String] = ["_fossil_mirror"]


func before_test() -> void:
	_crossings = [Vector3i(8, 5, 26), Vector3i(25, 6, 26), Vector3i(43, 5, 26)]
	_band = Vector2i(26, 29)


func test_a_wave_stalled_before_three_walled_passes_shoots_a_wall_and_reaches_the_base() -> void:
	for suffix: String in SUFFIXES:
		var path: String = "%s%s.tres" % [STEM, suffix]
		# The control: the same walled passes with the answer off. It sends no ATTACK at all (in
		# some
		# scenarios the wave's own fire still brings a wall down, which is why the outcome alone is
		# not
		# the difference).
		_start(path, START.x, START.y, "normal", true, 0)
		for index: int in _crossings.size():
			_seal_crossing(index)
		var standing: int = _walls_alive()
		_run_until(_reached_base)
		assert_int(_ai.army.stall_attacks()).override_failure_message(suffix).is_equal(0)
		assert_int(_first_attack).override_failure_message(suffix).is_equal(0)
		# The answer on.
		_start(path, START.x, START.y)
		for index: int in _crossings.size():
			_seal_crossing(index)
		for index: int in _crossings.size():
			assert_bool(_blocked(index)).override_failure_message(suffix).is_true()
		_run_until(_reached_base)
		assert_bool(_reached_base()).override_failure_message(suffix).is_true()
		assert_int(_walls_alive()).override_failure_message(suffix).is_less(standing)
		assert_int(_ai.army.stall_attacks()).override_failure_message(suffix).is_greater(0)
		# The first ATTACK is on a wall, one of the nearest to the army (not the farthest).
		assert_bool(_walls.has(_first_attack)).override_failure_message(suffix).is_true()
		assert_int(_attack_gap).override_failure_message(suffix).is_less_equal(
			_nearest_gap + 3 * World.MILLI_PER_TILE
		)
		# Once the wall is down the wave goes back to its target.
		assert_int(_ai.army.stall_retries()).override_failure_message(suffix).is_greater(0)


## The REAL case (P555c): the wave starts in the dark in front of the ridge (the tanks at (18, 23)),
## stalls with no enemy building in view, and sends scouts to unexplored ground on the target's side
## until the walls come into view; then the stall answer shoots a wall and the base falls or is
## reached. The control with no scouts never gets there: 14 of 14 walls stand and nothing is sent.
func test_a_blind_wave_scouts_finds_the_walls_and_reaches_the_base() -> void:
	for suffix: String in SUFFIXES:
		var path: String = "%s%s.tres" % [STEM, suffix]
		_start(path, BLIND.x, BLIND.y, "normal", false, -1, 0)
		_tanks_only()
		for index: int in _crossings.size():
			_seal_crossing(index)
		var standing: int = _walls_alive()
		_run_until(_reached_base)
		assert_int(_ai.army.stall_scouts()).override_failure_message(suffix).is_equal(0)
		# The fossil wave never sees the walls from where it stops; the renew wave's sight reaches
		# them, so it is not blind there and gets through without scouts.
		if BLIND_SUFFIXES.has(suffix):
			assert_bool(_reached_base()).override_failure_message(suffix).is_false()
			assert_int(_walls_alive()).override_failure_message(suffix).is_equal(standing)
		_start(path, BLIND.x, BLIND.y, "normal", false)
		for index: int in _crossings.size():
			_seal_crossing(index)
		_run_until(_reached_base)
		assert_bool(_reached_base()).override_failure_message(suffix).is_true()
		assert_int(_walls_alive()).override_failure_message(suffix).is_less(standing)
		if BLIND_SUFFIXES.has(suffix):
			assert_int(_ai.army.stall_scouts()).override_failure_message(suffix).is_greater(0)


## The control's wave is the `TANKS` tanks alone: the scenario's own mobile rows of player 1 (two
## rifle squads, the units that scout in the run with scouts) leave. With scouts off they would
## still march with the wave, and a foot squad is another movement class (it crosses the scrub that
## stops a tank), so it walks its own route to the target; the first one that comes within sight of
## a wall puts the wall in the AI's view, which is the sight this control says the wave does not
## have. Where and when it arrives is a matter of its path and of the tick it was ordered on, not of
## the blindness the case is about, so the control has the tanks alone and the premise (no unit
## of the wave goes near the walls) does not depend on any line-check phase. The same goes for the
## units the AI would train meanwhile (a squad that joins the wave late, after about 5000 ticks,
## walks up to a wall and gives it away): player 1 has no credits and no income, so none comes.
func _tanks_only() -> void:
	for row: int in _world.unit_count():
		var id: int = _world.unit_id[row]
		if _world.owner[row] == 1 and _world.type_speed[_world.type_index[row]] > 0:
			_world.hp[row] = 0 if not _tanks.has(id) else _world.hp[row]
	_world.remove_dead()
	_world.credits[1] = 0
	WorldLoad.set_income(_world, 1, 0)


## The scout cell is picked from the view alone: the nearest cell the player has not explored on
## the target's side. Explored cells and unexplored ones behind the wave are never picked, and the
## pick follows what the view says is explored.
func test_the_scout_cell_is_the_nearest_unexplored_cell_the_view_shows_on_the_targets_side(
) -> void:
	_start("%s.tres" % STEM, 12, 19, "normal", false)
	var cols: int = _world.map_cols
	var stall: AiStall = AiStall.create(Opp.def_of("fossil"))
	var at: Vector2i = Vector2i(20500, 20500)
	var aim: Vector2i = Vector2i(40500, 40500)
	var first: int = stall.scout_cell(PlayerView.of(_world, 1), at, aim)
	_assert_nearest_unexplored(first, cols, at)
	assert_int(first % cols % AiStall.scan_stride(cols, _world.map_rows, 512)).is_equal(0)
	# What the player explores changes the pick: everything within 8 tiles of it is explored now.
	for cell: int in cols * _world.map_rows:
		var dx: int = cell % cols - first % cols
		var dy: int = cell / cols - first / cols
		if dx * dx + dy * dy <= 64:
			_world.fog.explored[cell] = 1
	var second: int = stall.scout_cell(PlayerView.of(_world, 1), at, aim)
	assert_int(second).is_not_equal(first)
	_assert_nearest_unexplored(second, cols, at)


## `picked` is unexplored in the view, on the side of the target (the dot product with the way
## (20, 20) is above 0) and no unexplored cell on that side is nearer.
func _assert_nearest_unexplored(picked: int, cols: int, at: Vector2i) -> void:
	var view: PlayerView = PlayerView.of(_world, 1)
	assert_bool(picked >= 0).is_true()
	assert_bool(view.is_explored(picked)).is_false()
	var gap: Vector2i = Vector2i(picked % cols * 1000 + 500, picked / cols * 1000 + 500) - at
	assert_int(gap.x + gap.y).is_greater(0)
	var stride: int = AiStall.scan_stride(cols, _world.map_rows, 512)
	for cell: int in cols * _world.map_rows:
		if view.is_explored(cell) or cell % cols % stride != 0 or cell / cols % stride != 0:
			continue
		var other: Vector2i = Vector2i(cell % cols * 1000 + 500, cell / cols * 1000 + 500) - at
		if other.x + other.y > 0:
			assert_bool(other.length_squared() < gap.length_squared()).is_false()


func test_the_stall_answer_and_the_army_name_no_map_or_world() -> void:
	var banned: Array[String] = [
		"MapDef",
		"World",
		"terrain",
		".rows",
		"move_cost",
		"fog.",
		"_input",
		"placement(",
		"ore_cells"
	]
	for file: String in ["AiStall.gd", "AiArmy.gd"]:
		var text: String = FileAccess.get_file_as_string("res://game/ai/" + file)
		for word: String in banned:
			assert_bool(text.contains(word)).override_failure_message(file + ": " + word).is_false()
