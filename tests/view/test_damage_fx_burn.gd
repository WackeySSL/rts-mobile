extends "res://tests/view/support/damage_fx_suite.gd"
## The burn points (P754, Michael 2026-11-29): at KRITISK the fire comes from the broken parts. A
## sheet's `burn2` points each burn one small fire with a strong glow, soot and sparks, the
## `damage` and `dmg_gas` points no longer burn, and a `dmg_spark` point still sparks; at SKADET a
## building only smokes (B26: a gas point also burns its jet). The run is the same twice. Fixture:
## support/damage_fx_suite.gd with three burn points added after its five emitters.

const Anchor: GDScript = preload("res://tests/view/support/coded_anchor.gd")
const IDS: Array[int] = [1, 2, 3, 4]
const SPAWNS: Array = [[1, 4, 4], [1, 12, 4], [1, 20, 4], [1, 4, 12]]
const BURNS: Array[Vector2] = [Vector2(-40.0, -60.0), Vector2(30.0, -50.0), Vector2(0.0, -90.0)]
const FIRST_BURN: int = 5  ## The emitter index of the first burn point.
const DAMAGE: int = 1
const GAS: Array[int] = [2, 3]
const SPARK: int = 4


func before_test() -> void:
	_open(SPAWNS, [QUIET, 0, 0, 0, 0], true, BURNS)


func test_at_kritisk_every_burn_point_burns_one_small_fire_with_a_strong_glow() -> void:
	for id: int in IDS:
		_air.damage().clear()
		_only(id)
		_hp(id, 10)
		_only(id)
		_camera.position = _centre(id)
		var most: Array[int] = [0, 0, 0]
		for tick: int in range(START, START + 60):
			Rig.deliver(_runner, PackedInt32Array(), tick)
			for k: int in BURNS.size():
				var spot: Vector2 = _spot(id, FIRST_BURN + k)
				var fires: int = _at_styles(spot, ["fire"])
				most[k] = maxi(most[k], fires)
				# One glow a point; a flame never without it.
				assert_int(_at_styles(spot, ["glow_strong"])).is_less_equal(1)
				assert_int(_at_styles(spot, ["fire_big", "jet", "glow_weak", "glow_jet"])).is_equal(
					0
				)
		for k: int in BURNS.size():
			var styles: Array = _styles_at(_spot(id, FIRST_BURN + k))
			var note: String = "id %d burn %d" % [id, k]
			assert_array(styles).override_failure_message(note).contains(
				["fire", "glow_strong", "soot", "spark"]
			)
			assert_bool(styles.has("smoke")).override_failure_message(note).is_false()
			assert_int(most[k]).override_failure_message(note).is_greater_equal(1)
		# The old damage points do not burn any more; the spark point still sparks.
		for index: int in [DAMAGE] + GAS:
			assert_array(_styles_at(_spot(id, index))).is_empty()
		assert_array(_styles_at(_spot(id, SPARK))).is_equal(["spark"])


func test_the_kritisk_flame_count_per_point_is_one_burning_fire_and_one_glow() -> void:
	# After the first cycle every burn point holds a fire and exactly one glow at every tick: each
	# point is a fire of its own, with its own phase.
	_only(1)
	_hp(1, 10)
	_only(1)
	_camera.position = _centre(1)
	var span: int = ceili(_life.damage_emit_ms[&"fire"] * 15.0 / 1000.0)
	var lit_at: Array[int] = [-1, -1, -1]  ## The tick each point first holds a fire.
	for tick: int in range(START, START + 60):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		for k: int in BURNS.size():
			var spot: Vector2 = _spot(1, FIRST_BURN + k)
			if lit_at[k] < 0 and _at_styles(spot, ["fire"]) > 0:
				lit_at[k] = tick
			if tick < START + span:
				continue
			var note: String = "tick %d burn %d" % [tick, k]
			assert_int(_at_styles(spot, ["glow_strong"])).override_failure_message(note).is_equal(1)
			assert_int(_at_styles(spot, ["fire"])).override_failure_message(note).is_greater(0)
	# Phases of their own: the three points do not all light on the same tick.
	assert_bool(lit_at[0] == lit_at[1] and lit_at[1] == lit_at[2]).is_false()


func test_at_skadet_a_building_with_burn_points_only_smokes_and_a_gas_point_adds_its_jet() -> void:
	for id: int in IDS:
		_air.damage().clear()
		_only(id)
		_hp(id, 60)
		_only(id)
		_run(START, START + 60)
		var styles: Dictionary = {}
		for puff: Array in _puffs():
			styles[puff[0]] = true
		var want: Array = [DamageFx.Style.SMOKE]
		if _first_point(id) in GAS:  # B26: the one exception, a gas point's jet and its glow.
			want.append_array([DamageFx.Style.JET, DamageFx.Style.GLOW_JET])
		want.sort()
		var got: Array = styles.keys()
		got.sort()
		assert_array(got).override_failure_message("id %d" % id).is_equal(want)
		for k: int in BURNS.size():  # The broken part is not drawn yet: nothing from it.
			assert_array(_styles_at(_spot(id, FIRST_BURN + k))).is_empty()


func test_the_same_run_twice_gives_the_same_puffs() -> void:
	var first: Array = _log()
	var second: Array = _log()
	assert_int(first.size()).is_greater(0)
	assert_array(second).is_equal(first)


## The live puffs of building 2 at KRITISK over 50 ticks, from a cleared ring.
func _log() -> Array:
	_air.damage().clear()
	_only(2)
	_hp(2, 10)
	_only(2)
	_run(START, START + 50)
	return _puffs()


## How many puffs of the styles `names` lie at `spot` (within a pixel).
func _at_styles(spot: Vector2, names: Array) -> int:
	var count: int = 0
	for puff: Array in _puffs():
		for name: String in names:
			if puff[0] == S[name] and (puff[1] as Vector2).distance_to(spot) < 1.0:
				count += 1
	return count


func test_every_kritisk_flame_has_its_base_on_its_burn_point_and_its_glow_on_it() -> void:
	_only(1)
	_hp(1, 10)
	_only(1)
	_camera.position = _centre(1)
	_run(START, START + 60)
	var seen: Array[int] = Anchor.anchored(_air.damage().ring, Anchor.DAMAGE_KIND)
	assert_int(seen[0]).is_greater(2)
	assert_int(seen[1]).is_equal(seen[0])
