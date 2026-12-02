extends "res://tests/view/support/damage_fx_suite.gd"
## The one exception to "SKADET is smoke only" (Michael, 2026-12-01, row B26; P754's rule): a
## SKADET building's `dmg_gas` points burn a gas jet and its weak glow, every other point stays
## smoke only, and KRITISK (fire from the `burn2` points) is unchanged. Checked on the crafted
## fixture and on every shipped building sheet, with every typed point burning at once.

const Anchor: GDScript = preload("res://tests/view/support/coded_anchor.gd")
const SKADET: int = 60  ## Percent of hp.
const KRITISK: int = 10
const TICKS: int = 90
const TYPED: Array[String] = ["damage", "dmg_gas", "dmg_spark"]
const FIRES: Array[String] = ["fire", "fire_big", "spark", "glow_weak", "glow_strong", "soot"]


func before_test() -> void:
	_open([[1, 4, 4]])
	_all_points_burn()


func test_a_skadet_gas_point_births_a_jet_and_its_weak_glow_and_nothing_else_burns() -> void:
	var seen: Dictionary = _seen(SKADET)
	for index: int in [2, 3]:
		assert_array(seen[index]).is_equal(["glow_jet", "jet", "smoke"])
	assert_array(seen[1]).is_equal(["smoke"])  # The damage point.
	assert_array(seen[4]).is_equal(["smoke"])  # The spark point.
	assert_array(seen[0]).is_empty()  # The ambient emitter is not a damage point.


func test_the_jet_lies_away_from_the_wall_and_its_nozzle_and_glow_sit_on_the_point() -> void:
	_hp(1, SKADET)
	_run(START, START + TICKS)
	var ring: FxRing = _air.damage().ring
	for style: int in [DamageFx.Style.JET, DamageFx.Style.GLOW_JET]:
		var kind: Dictionary[int, int] = {style: Anchor.DAMAGE_KIND[style]}
		var seen: Array[int] = Anchor.anchored(ring, kind)
		assert_int(seen[0]).is_greater(0)
		assert_int(seen[1]).is_equal(seen[0])
	var sides: Array[int] = [0, 0]  ## Jets planned at the right point (2) and the left one (3).
	for slot: int in ring.count():
		if ring.puff_style(slot) != DamageFx.Style.JET:
			continue
		ring.plan(ring.puff_born(slot))
		for index: int in ring.quad_count():
			var mine: bool = ring.quad_base(index).distance_to(ring.puff_at(slot)) < 1.0
			if ring.quad_kind(index) == DamageFx.K_JET and ring.quad_age(index) <= 0.0 and mine:
				var left: bool = ring.puff_at(slot).x < _centre(1).x
				assert_bool(ring.quad_flipped(index)).is_equal(left)  # Away from the wall.
				sides[1 if left else 0] += 1
	assert_int(sides[0]).is_greater(0)
	assert_int(sides[1]).is_greater(0)


func test_a_building_at_full_health_has_no_jet_and_kritisk_has_none_either() -> void:
	_hp(1, 100)
	_run(START, START + TICKS)
	assert_int(_air.damage().ring.count()).is_equal(0)
	var seen: Dictionary = _seen(KRITISK)
	for index: int in seen:
		for name: String in ["jet", "glow_jet"]:
			assert_bool((seen[index] as Array).has(name)).is_false()


func test_reduced_keeps_the_jet_and_its_glow_like_the_other_skadet_effects() -> void:
	_life.reduced = true
	var seen: Dictionary = _seen(SKADET)
	assert_array(seen[2]).is_equal(["glow_jet", "jet", "smoke"])
	assert_array(seen[3]).is_equal(["glow_jet", "jet", "smoke"])


func test_a_gas_point_out_of_view_or_of_a_hidden_enemy_births_no_jet() -> void:
	_hp(1, SKADET)
	_camera.position = _centre(1) + Vector2(4000.0, 0.0)
	_run(START, START + TICKS)
	assert_int(_air.damage().ring.count()).is_equal(0)
	_open([[2, 4, 4]], [QUIET, 0, 0, 0, 0], false)  # An enemy's, and no reveal.
	_all_points_burn()
	_hp(1, SKADET)
	_run(START, START + TICKS)
	assert_int(_air.damage().ring.count()).is_equal(0)


func test_on_every_shipped_sheet_skadet_is_smoke_only_except_at_the_gas_points() -> void:
	var sheets: Array[IsoSheetDef] = _shipped()
	assert_int(sheets.size()).is_greater(20)
	var with_gas: int = 0
	for sheet: IsoSheetDef in sheets:
		_open([[1, 4, 4]], [], true, [], sheet)
		_all_points_burn()
		var typed: Array[int] = _typed_points(sheet)
		for stage: int in [SKADET, KRITISK]:
			var seen: Dictionary = _seen(stage)
			for index: int in sheet.emitters.size():
				var note: String = (
					"%s point %d (%s) at %d" % [sheet.art_id, index, sheet.emitters[index], stage]
				)
				var names: Array = seen[index]
				var has: Callable = func(n: String) -> bool: return names.has(n)
				if not typed.has(index) or stage == KRITISK:
					# Not a damage point, or KRITISK: never a jet, and no burning at its
					# damage points (the `burn2` points burn instead; a spark point sparks).
					(
						assert_bool(has.call("jet") or has.call("glow_jet"))
						. override_failure_message(note)
						. is_false()
					)
					continue
				if sheet.emitters[index] == "dmg_gas":
					with_gas += 1
					assert_array(names).override_failure_message(note).is_equal(
						["glow_jet", "jet", "smoke"]
					)
				else:  # `damage`, `dmg_spark`: grey smoke only.
					assert_array(names).override_failure_message(note).is_equal(["smoke"])
			if stage == SKADET:  # And no puff of another style anywhere in the ring.
				for name: String in FIRES:
					assert_int(_count(name)).override_failure_message(sheet.art_id).is_equal(0)
	assert_int(with_gas).is_greater(5)


## Every typed damage point of the fixture burns at once (the pick would choose one at SKADET).
func _all_points_burn() -> void:
	_life.damage_burning_points = PackedInt32Array([DamageFx.MAX_POINTS, DamageFx.MAX_POINTS])


## The emitter indices of `sheet` that `DamageFx` takes as damage points (the first four typed).
func _typed_points(sheet: IsoSheetDef) -> Array[int]:
	var found: Array[int] = []
	for index: int in sheet.emitters.size():
		if TYPED.has(sheet.emitters[index]) and found.size() < DamageFx.MAX_POINTS:
			found.append(index)
	return found


## Runs building 1 at `percent` of its hp and returns, per emitter index, the sorted names of the
## styles that were ever in the ring at its spot.
func _seen(percent: int) -> Dictionary:
	_hp(1, percent)
	_camera.position = _centre(1)
	var found: Dictionary = {}
	for index: int in _def.emitters.size():
		found[index] = []
	for tick: int in range(START, START + TICKS):
		Rig.deliver(_runner, PackedInt32Array(), tick)
		for index: int in _def.emitters.size():
			for name: String in _styles_at(_spot(1, index)):
				if not (found[index] as Array).has(name):
					(found[index] as Array).append(name)
	for index: int in found:
		(found[index] as Array).sort()
	return found


## The shipped building sheets (assets/art/iso/<faction>/bld/*_sheet.tres).
func _shipped() -> Array[IsoSheetDef]:
	var found: Array[IsoSheetDef] = []
	for faction: String in DirAccess.get_directories_at("res://assets/art/iso"):
		var dir: String = "res://assets/art/iso/%s/bld" % faction
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with("_sheet.tres"):
				var sheet: IsoSheetDef = load("%s/%s" % [dir, file]) as IsoSheetDef
				if sheet != null and sheet.emitters.size() > 0:
					found.append(sheet)
	return found
