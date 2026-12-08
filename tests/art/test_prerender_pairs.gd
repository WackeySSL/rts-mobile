extends GdUnitTestSuite
## The shape pairs of the pre-rendered buildings (plan rows P645a on, ADR 0050 amendment A4 and ADR
## 0053's "Per building batch"): a Facet building and its Ironward counterpart, both PNG frames,
## overlap less than `MAX_OVERLAP` at 32 px, in d06 and in d10. A building has one view, so the
## two directions give the same mask; the check is made in both as the SVG pairs' is.

const MAX_OVERLAP: float = 0.85
const PAIR_DIRS: Array[int] = [6, 10]
const PAIRS: Array[Array] = [
	[&"headquarters", &"renew_hq"],
	[&"refinery", &"renew_refinery"],
	[&"vehicle_factory", &"renew_factory"],
	[&"fossil_airfield", &"renew_airfield"],
	[&"fossil_space", &"renew_space"],
	[&"fossil_strike", &"renew_strike"]
]
const Pictures: GDScript = preload("res://tests/art/building_picture_support.gd")


func test_a_pre_rendered_facet_building_reads_apart_from_its_ironward_counterpart() -> void:
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	for pair: Array in PAIRS:
		var first: IsoSheetDef = index.sheet(pair[0])
		var second: IsoSheetDef = index.sheet(pair[1])
		assert_bool(first.png and second.png).override_failure_message(str(pair)).is_true()
		for dir: int in PAIR_DIRS:
			var overlap: float = Pictures.overlap(
				Pictures.mask_32(Pictures.default_picture(first, dir)),
				Pictures.mask_32(Pictures.default_picture(second, dir))
			)
			(
				assert_float(overlap)
				. override_failure_message(
					"%s against %s in d%02d: %.3f" % [pair[0], pair[1], dir, overlap]
				)
				. is_less(MAX_OVERLAP)
			)
