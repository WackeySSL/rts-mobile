extends GdUnitTestSuite
## Row 114c (plan docs/plans/row114-head-dmg2.md, ADR 0029 section 5 amendment of 2026-12-08): a
## turning head counts in the KRITISK rule. Every pre-rendered building keeps 20 to 50 % of its
## intact picture's team colour at KRITISK, a head counted in all 16 directions, worst case (D1),
## measured on the published PNGs (D4). The four head towers char the upper half of their team ring
## (D2', Michael 2026-12-08) in `head_dmg2` and keep the barrels as they are.

const Support: GDScript = preload("res://tests/art/artgen_v5_support.gd")
const MODEL: String = "res://assets/art/models/%s/%s.tres"
const TOWERS: Array[StringName] = [&"defence_turret", &"fossil_aa", &"renew_defence", &"renew_aa"]
## The fraction of a head's team colour that `head_dmg2` keeps: the lower half of the ring, which
## the split puts about half way (the plan's table allows 0.02 to 0.98 for the gun turret, 0.09 to
## 0.71 for the flak tower, 0.13 to 0.91 and at most 0.80 for the Facet pair).
const KEPT: Vector2 = Vector2(0.15, 0.70)
## Outside the ring's mask (its team px grown by GROW) the two bakes are separate renders of the
## same meshes: a px may move by at most `OUTSIDE_TOLERANCE` in 1/255, and only a few move at all.
## The Ironward heads differ by at most 2 there; the Facet ceramic eave over the ring catches the
## char's reflection, so up to 23 for a handful of px (measured by row 114c, the bound pinned here).
const OUTSIDE_TOLERANCE: int = 24
## Of the opaque px outside the mask, at most this fraction differs by more than 2.
const OUTSIDE_MOVED: float = 0.02
## The ring mask is grown by this many px.
const GROW: int = 2

var _index: IsoIndex = null
var _moved: float = 0.0  ## The share of px `_outside_difference` found moved by more than 2.


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func _model(id: StringName) -> ArtModel:
	return load(MODEL % [_index.sheet(id).faction, id]) as ArtModel


## ADR 0029 section 5, D4: every owned (pre-rendered) building, on its published PNGs.
func test_every_owned_building_keeps_20_to_50_percent_at_kritisk() -> void:
	var owned: PackedStringArray = OwnedIds.read()
	assert_int(owned.size()).is_equal(26)
	for id: String in owned:
		var sheet: IsoSheetDef = _index.sheet(StringName(id))
		assert_bool(sheet.png).override_failure_message(id).is_true()
		var problems: PackedStringArray = Support.share_problems(_model(StringName(id)), sheet)
		assert_array(Array(problems)).override_failure_message(id).is_empty()


## D1: a head building is held in each of its 16 directions, and the share counts the head.
func test_the_four_head_towers_hold_the_band_in_every_direction() -> void:
	var band: Vector2 = Support.SHARE_BANDS[1]
	for id: StringName in TOWERS:
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_bool(sheet.has_part(&"head_dmg2")).override_failure_message(String(id)).is_true()
		var shares: PackedFloat32Array = Support.kritisk_shares(_model(id), sheet)
		assert_int(shares.size()).is_equal(16)
		for dir: int in 16:
			(
				assert_float(shares[dir])
				. override_failure_message("%s d%02d: %.3f" % [id, dir, shares[dir]])
				. is_between(band.x, band.y)
			)


## The head's team colour is counted: with the head unchanged at KRITISK these towers would read
## above 50 % (the measure the row was made for).
func test_a_head_left_unchanged_would_break_the_band() -> void:
	var broken: int = 0
	for id: StringName in TOWERS:
		var sheet: IsoSheetDef = _index.sheet(id)
		var hull: Image = IsoAtlas.read_png(sheet.path(&"hull", -1))
		var intact: float = TeamRecolour.coverage(hull)
		var shares: PackedFloat32Array = Support.kritisk_shares(_model(id), sheet)
		var worst: float = 0.0
		for dir: int in 16:
			var head: float = TeamRecolour.coverage(IsoAtlas.read_png(sheet.path(&"head", dir)))
			var charred: float = TeamRecolour.coverage(
				IsoAtlas.read_png(sheet.path(&"head_dmg2", dir))
			)
			# Today's rule with the head kept: the body's share plus the whole head.
			var body: float = shares[dir] * (intact + head) - charred
			worst = maxf(worst, (body + head) / (intact + head))
		if worst > Support.SHARE_BANDS[1].y:
			broken += 1
	assert_int(broken).is_greater_equal(3)


## D2': the upper half of the ring is charred, the lower half is team colour still.
func test_head_dmg2_keeps_a_part_of_the_ring_and_no_more_than_the_head() -> void:
	for id: StringName in TOWERS:
		var sheet: IsoSheetDef = _index.sheet(id)
		for dir: int in 16:
			var head: float = TeamRecolour.coverage(IsoAtlas.read_png(sheet.path(&"head", dir)))
			var kept: float = TeamRecolour.coverage(
				IsoAtlas.read_png(sheet.path(&"head_dmg2", dir))
			)
			var fraction: float = kept / maxf(head, 1.0)
			(
				assert_float(fraction)
				. override_failure_message("%s d%02d: kept %.3f" % [id, dir, fraction])
				. is_between(KEPT.x, KEPT.y)
			)


## The barrels stay: outside the ring (its team px grown by one) `head_dmg2` is `head`, and the
## alpha is the same everywhere.
func test_head_dmg2_differs_from_the_head_only_at_the_ring() -> void:
	for id: StringName in TOWERS:
		var sheet: IsoSheetDef = _index.sheet(id)
		for dir: int in 16:
			var head: Image = IsoAtlas.read_png(sheet.path(&"head", dir))
			var charred: Image = IsoAtlas.read_png(sheet.path(&"head_dmg2", dir))
			assert_vector(Vector2(head.get_size())).is_equal(Vector2(charred.get_size()))
			var worst: int = _outside_difference(head, charred)
			var moved: float = _moved
			(
				assert_int(worst)
				. override_failure_message("%s d%02d: %d" % [id, dir, worst])
				. is_less_equal(OUTSIDE_TOLERANCE)
			)
			(
				assert_float(moved)
				. override_failure_message("%s d%02d: moved %.4f" % [id, dir, moved])
				. is_less_equal(OUTSIDE_MOVED)
			)
			assert_int(_alpha_difference(head, charred)).is_equal(0)


## The head's frames and their boxes are the same size: the swap never moves a px.
func test_head_dmg2_has_the_heads_canvas_anchor_and_boxes() -> void:
	for id: StringName in TOWERS:
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_vector(Vector2(sheet.frame_size(&"head_dmg2"))).is_equal(
			Vector2(sheet.frame_size(&"head"))
		)
		assert_vector(Vector2(sheet.anchor(&"head_dmg2"))).is_equal(Vector2(sheet.anchor(&"head")))
		for dir: int in 16:
			assert_object(sheet.frame_box(&"head_dmg2", dir)).is_not_null()


## The largest channel difference over the px that are not within one px of a team px of `head`.
func _outside_difference(head: Image, charred: Image) -> int:
	var width: int = head.get_width()
	var height: int = head.get_height()
	var team: PackedByteArray = PackedByteArray()
	team.resize(width * height)
	for y: int in height:
		for x: int in width:
			var c: Color = head.get_pixel(x, y)
			if c.a > 0.0 and c.r > c.g + 0.08 and c.b > c.g + 0.08:
				team[y * width + x] = 1
	var worst: int = 0
	var moved: int = 0
	var opaque: int = 0
	for y: int in height:
		for x: int in width:
			if _near(team, width, height, x, y):
				continue
			var a: Color = head.get_pixel(x, y)
			var b: Color = charred.get_pixel(x, y)
			var local: int = 0
			for ch: int in 3:
				local = maxi(local, absi(roundi((a[ch] - b[ch]) * 255.0)))
			worst = maxi(worst, local)
			if a.a > 0.0:
				opaque += 1
				moved += 1 if local > 2 else 0
	_moved = float(moved) / maxf(float(opaque), 1.0)
	return worst


func _near(mask: PackedByteArray, width: int, height: int, x: int, y: int) -> bool:
	for dy: int in range(-GROW, GROW + 1):
		for dx: int in range(-GROW, GROW + 1):
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and ny >= 0 and nx < width and ny < height and mask[ny * width + nx] == 1:
				return true
	return false


func _alpha_difference(head: Image, charred: Image) -> int:
	var worst: int = 0
	for y: int in head.get_height():
		for x: int in head.get_width():
			worst = maxi(
				worst, absi(roundi((head.get_pixel(x, y).a - charred.get_pixel(x, y).a) * 255.0))
			)
	return worst
