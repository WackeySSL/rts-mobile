extends GdUnitTestSuite
## Row 129 (Michael picked option (a) of the proof, 2026-12-09): the three KRITISK flame points
## (`burn2`) of the four 1x1 head towers lie low and out, on the hull-wall base at the plinth
## edge, not on the turning head. Pinned to the formula of the approved proof (art px from the
## footprint centre, before WorldSort.ART_SCALE), with h the tower's half-width of that edge:
##   P1 = (64h, 32h - 14), P2 = (-64h, 32h - 14), P3 = (0, 64h - 14), in the sheet's order.
## The formula, not a looser "below the head" rule: the rule would pass the old points on the
## plinth top too, and Michael approved this exact look. 1 px of tolerance covers the 0.1 px
## snap of the baked sheet and the model's 2-decimal tile coordinates.

const HALF: Dictionary[StringName, float] = {
	&"defence_turret": 0.42, &"fossil_aa": 0.34, &"renew_defence": 0.45, &"renew_aa": 0.37
}
const LIFT: float = 14.0
const TOLERANCE: float = 1.0

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func _burn_points(id: StringName) -> Array[Vector2]:
	var sheet: IsoSheetDef = _index.sheet(id)
	var found: Array[Vector2] = []
	for index: int in sheet.emitters.size():
		if sheet.emitters[index] == String(ArtModel.BURN):
			found.append(sheet.emitter_point(index, -1))
	return found


func test_each_head_tower_burns_at_the_wall_base_points_of_option_a() -> void:
	for id: StringName in HALF:
		var h: float = HALF[id]
		var want: Array[Vector2] = [
			Vector2(64.0 * h, 32.0 * h - LIFT),
			Vector2(-64.0 * h, 32.0 * h - LIFT),
			Vector2(0.0, 64.0 * h - LIFT)
		]
		var got: Array[Vector2] = _burn_points(id)
		assert_int(got.size()).override_failure_message(String(id)).is_equal(3)
		for k: int in mini(got.size(), 3):
			var note: String = "%s burn point %d: %s, wanted %s" % [id, k, got[k], want[k]]
			assert_float(got[k].distance_to(want[k])).override_failure_message(note).is_less(
				TOLERANCE
			)


## `emitter_quiet` is index-keyed: Rail Battery's first burn point (index 2, after the two damage
## points) keeps its `b2` group, so it still marks the same logical point.
func test_rail_battery_keeps_its_b2_point_first_and_its_quiet_index() -> void:
	var sheet: IsoSheetDef = _index.sheet(&"renew_defence")
	assert_str(sheet.emitters[2]).is_equal(String(ArtModel.BURN))
	assert_int(sheet.emitter_quiet[2]).is_equal(2)
	assert_int(sheet.emitter_quiet[3]).is_equal(0)
	assert_int(sheet.emitter_quiet[4]).is_equal(0)
