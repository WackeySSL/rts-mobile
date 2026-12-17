extends GdUnitTestSuite
## The back crest's two pieces (row 254, `CrestShade`): the soft shadow alone, which `WallLayer`
## draws with nearest filtering, and the drop line, drawn under the lip with linear filtering. They
## never overlap, the shadow is capped earth (never near black) and leaves the canvas's top row.

const CrestShade: GDScript = preload("res://tools/prerender/CrestShade.gd")
const KitDef: GDScript = preload("res://game/view/TerrainKitDef.gd")


func test_the_shadow_and_the_drop_line_never_overlap() -> void:
	var head: int = KitDef.CREST_HEAD
	var shadows: int = 0
	var drops: int = 0
	for mask: String in ["n", "ne", "nw", "inner_n"]:
		for i: int in 128:
			for j: int in 80:
				var u: float = -1.0 + (i + 0.5) / 64.0
				var v: float = -2.4 + j * 0.03
				var shade: float = CrestShade.shade(mask, u, v, head)
				var drop: float = CrestShade.drop(mask, u, v)
				assert_bool(shade > 0.0 and drop > 0.0).is_false()
				assert_float(shade).is_less_equal(CrestShade.SHADOW_MAX)
				shadows += int(shade > 0.0)
				drops += int(drop > 0.0)
	assert_int(shadows).is_greater(1000)
	assert_int(drops).is_greater(20)


func test_the_shadow_is_earth_capped_and_leaves_the_top_row() -> void:
	assert_float(CrestShade.SHADOW_MAX).is_less_equal(0.75)
	var head: int = KitDef.CREST_HEAD
	var top_v: float = (0.5 - float(40 + head)) / 32.0  # The canvas's top row's centre.
	for mask: String in ["n", "ne", "nw", "inner_n"]:
		for x: int in 128:
			var u: float = (float(x) + 0.5 - 64.0) / 64.0
			assert_float(CrestShade.shade(mask, u, top_v, head)).is_equal(0.0)


func test_a_mask_paints_only_its_own_half() -> void:
	var head: int = KitDef.CREST_HEAD
	assert_float(CrestShade.shade("ne", -0.5, -0.8, head)).is_equal(0.0)
	assert_float(CrestShade.shade("ne", 0.5, -0.8, head)).is_greater(0.0)
	assert_float(CrestShade.shade("nw", 0.5, -0.8, head)).is_equal(0.0)
	assert_float(CrestShade.shade("nw", -0.5, -0.8, head)).is_greater(0.0)
