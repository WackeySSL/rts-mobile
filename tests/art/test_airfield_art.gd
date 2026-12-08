extends GdUnitTestSuite
## The two airfields' art (plan row P245b, STYLE.md "The airfields"): the Derrick League's Flight
## Yard (`fossil_airfield`) and the Lumen Accord's Glide Deck (`renew_airfield`), each a 3 x 3 model
## with four landing pads at the corners of its footprint (the cells of `BuildingDef.pad_offsets`),
## a KRITISK picture, no SKADET picture (ADR 0034) and one cast shadow. It pins what the row
## promises: the sheet's parts, the pads where the data puts them, the team share at zoom 1 (the
## rule asks for 8 to 12 %), the KRITISK share in ADR 0029's band, a shadow that is one connected
## mark, and the silhouettes at 32 px in greyscale against every other building. That the bytes
## equal a fresh run is test_artgen.gd.

const MODEL: String = "res://assets/art/models/%s/%s.tres"
const Support: GDScript = preload("res://tests/art/building_picture_support.gd")
const DamageSupport: GDScript = preload("res://tests/art/artgen_v5_support.gd")
const IDS: Array[StringName] = [&"fossil_airfield", &"renew_airfield"]
const FACTION: Dictionary[StringName, StringName] = {
	&"fossil_airfield": &"fossil", &"renew_airfield": &"renew"
}
const VIEW_DIR: Dictionary[StringName, int] = {&"fossil": 6, &"renew": 10}
## Each pad's team ring: three offsets across it (between the pad's inner face and its rim; the
## radius of the Glide Deck's round pad, the half side of the Flight Yard's square one), its top
## height, and the share of its 12 points that must show the team key. The Glide Deck's back pad
## shows 7 of 12 (its front half sits behind the terminal in the approved view), so half the ring
## is the bound: a pad behind a building shows none of it.
const RING_OFFSETS: Dictionary[StringName, Array] = {
	&"fossil": [0.36, 0.385, 0.41], &"renew": [0.36, 0.39, 0.42]
}
const RING_Z: Dictionary[StringName, float] = {&"fossil": 0.1, &"renew": 0.17}
const RING_SEEN: float = 0.5
## Michael, 2026-12-07: no light and no mast on or by a landing pad; the light is on the tower.
## The pad's zone: within `PAD_CLEAR` of its centre (a radius round the Glide Deck's round pad, a
## half side for the Flight Yard's square one, whose hangar walls stand just past its edge).
## Nothing in it rises over `PAD_CLEAR_Z`, and no part in it is of the light's material.
const PAD_CLEAR: Dictionary[StringName, float] = {&"fossil": 0.47, &"renew": 0.6}
const PAD_CLEAR_Z: float = 0.3
const LIGHT: Dictionary[StringName, StringName] = {&"fossil": &"lamp", &"renew": &"mint"}
## The tower's group, whose topmost part is the light.
const TOWER: Dictionary[StringName, StringName] = {&"fossil": &"mast", &"renew": &"pylon"}
const DETAIL: String = "res://assets/art/models/%s/%s_detail.tres"
const SHARE: Vector2 = Vector2(0.08, 0.12)
const MAX_OVERLAP: float = 0.85
## The pad cells of the data, 3 x 3 with the centre of the footprint at the origin.
const PAD_CELLS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func test_a_sheet_has_a_body_a_kritisk_patch_and_a_shadow_and_the_card() -> void:
	for id: StringName in IDS:
		var model: ArtModel = load(MODEL % [FACTION[id], id]) as ArtModel
		assert_array(Array(model.problems())).override_failure_message(String(id)).is_empty()
		assert_int(model.footprint).is_equal(3)
		assert_bool(model.silhouette.contains("\n")).is_false()
		var sheet: IsoSheetDef = _index.sheet(id)
		assert_array(Array(sheet.parts)).override_failure_message(String(id)).is_equal(
			["hull", "dmg2", "shadow"]
		)
		assert_bool(sheet.has_part(&"dmg1")).is_false()  # No SKADET picture (ADR 0034).
		# A pre-rendered building has a PNG card (ADR 0053 section 5).
		var ext: String = "png" if sheet.png else "svg"
		assert_bool(sheet.icon.ends_with("item_%s.%s" % [id, ext])).is_true()
		assert_bool(FileAccess.file_exists(sheet.icon)).is_true()


## The four pads sit where the airfield's data puts its pad cells: one flat team-ringed pad
## primitive group per corner cell, centred on the cell.
func test_the_four_pads_sit_on_the_pad_cells_of_the_data() -> void:
	for id: StringName in IDS:
		var def: BuildingDef = load("res://data/units/%s.tres" % id) as BuildingDef
		assert_int(def.pads).is_equal(4)
		var model: ArtModel = load(MODEL % [FACTION[id], id]) as ArtModel
		var rings: Array[Vector2] = []
		for prim: ArtPrim in model.primitives(&"hull"):
			if String(prim.group).begins_with("padring"):
				rings.append(prim.centre)
				assert_str(String(prim.material)).override_failure_message(String(id)).is_equal(
					"team"
				)
		assert_int(rings.size()).override_failure_message(String(id)).is_equal(4)
		for cell: Vector2i in def.pad_offsets:
			var want: Vector2 = Vector2(cell) - Vector2(1.0, 1.0)
			assert_bool(rings.has(want)).override_failure_message("%s %s" % [id, want]).is_true()
			assert_bool(cell in PAD_CELLS).is_true()


## Michael, 2026-12-07: a light does not stand on a landing pad; each airfield's light sits on
## top of its tower (the Flight Yard's steel mast, the Glide Deck's pylon). The tower's topmost
## part is of the light's material.
func test_each_airfields_light_is_on_top_of_its_tower() -> void:
	for id: StringName in IDS:
		var faction: StringName = FACTION[id]
		var model: ArtModel = load(MODEL % [faction, id]) as ArtModel
		var top: ArtPrim = null
		for prim: ArtPrim in model.primitives(&"hull"):
			if prim.group != TOWER[faction]:
				continue
			if top == null or prim.z0 + prim.size.z > top.z0 + top.size.z:
				top = prim
		assert_object(top).override_failure_message(String(id)).is_not_null()
		assert_str(String(top.material)).override_failure_message(String(id)).is_equal(
			String(LIGHT[faction])
		)


## No light and no mast stand on or by a pad (Michael, 2026-12-07): no part of the model or of its
## detail data in a pad's zone (`PAD_CLEAR`) rises over `PAD_CLEAR_Z` or is of the light's material.
func test_no_light_and_no_mast_stand_on_or_by_a_pad() -> void:
	for id: StringName in IDS:
		var faction: StringName = FACTION[id]
		var parts: Array[Array] = []  # [x, y, top, material]
		var model: ArtModel = load(MODEL % [faction, id]) as ArtModel
		for prim: ArtPrim in model.primitives(&"hull"):
			parts.append([prim.centre.x, prim.centre.y, prim.z0 + prim.size.z, prim.material])
		var detail: DetailModel = load(DETAIL % [faction, id]) as DetailModel
		for part: DetailPart in detail.parts:
			var lift: float = 0.0
			if part.shape == &"box":
				lift = part.size.z * 0.5
			elif part.shape == &"bar":
				lift = part.size.z
			# `b` is a second end only for a bar or a cylinder; for a torus or a dome it is an axis.
			var ends: bool = part.shape in [&"bar", &"cylinder"]
			var top: float = (maxf(part.a.z, part.b.z) if ends else part.a.z) + lift
			parts.append([part.a.x, part.a.y, top, part.material])
			if ends:
				parts.append([part.b.x, part.b.y, top, part.material])
		for cell: Vector2i in PAD_CELLS:
			var pad: Vector2 = Vector2(cell) - Vector2(1.0, 1.0)
			for item: Array in parts:
				if not _in_pad_zone(faction, Vector2(item[0], item[1]), pad):
					continue
				var where: String = "%s %s by pad %s" % [id, item, cell]
				assert_float(item[2]).override_failure_message(where).is_less_equal(PAD_CLEAR_Z)
				assert_str(String(item[3])).override_failure_message(where).is_not_equal(
					String(LIGHT[faction])
				)


## Each pad is seen in the default view at zoom 1, so no pad is hidden behind the hangar, the
## drums or the terminal: each shows its own team ring round its centre (`_ring_shows`). Neither
## airfield's pad carries a lamp mark (Michael, 2026-12-07).
func test_each_of_the_four_pads_shows_in_the_default_view() -> void:
	for id: StringName in IDS:
		var faction: StringName = FACTION[id]
		var picture: Image = Support.default_picture(_index.sheet(id), VIEW_DIR[faction])
		for cell: Vector2i in PAD_CELLS:
			(
				assert_bool(_ring_shows(picture, faction, Vector2(cell) - Vector2(1.0, 1.0)))
				. override_failure_message("%s pad %s" % [id, cell])
				. is_true()
			)


func test_the_team_share_of_the_default_view_is_8_to_12_percent_at_zoom_1() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		if sheet.png:
			continue  # Exact SVG key tones; a PNG's share is the coverage gate (ADR 0053, P644b).
		var picture: Image = Support.default_picture(sheet, VIEW_DIR[FACTION[id]])
		var share: float = Support.team_share(picture, FACTION[id])
		assert_float(share).override_failure_message("%s team share %.3f" % [id, share]).is_between(
			SHARE.x, SHARE.y
		)


## ADR 0029 section 5: the KRITISK picture keeps 20 to 50 % of the intact picture's team colour.
func test_the_kritisk_picture_keeps_its_team_colour_in_the_band() -> void:
	for id: StringName in IDS:
		var model: ArtModel = load(MODEL % [FACTION[id], id]) as ArtModel
		assert_array(Array(DamageSupport.share_problems(model))).is_empty()
		var share: float = DamageSupport.key_share(model, 2)
		var band: Vector2 = DamageSupport.SHARE_BANDS[1]
		assert_float(share).override_failure_message("%s: %.2f" % [id, share]).is_between(
			band.x, band.y
		)


func test_the_cast_shadow_is_one_connected_mark() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		var shadow: Image = Support.frame_image(sheet.path(&"shadow", -1), 1.0)
		shadow.convert(Image.FORMAT_RGBA8)
		for y: int in shadow.get_height():
			for x: int in shadow.get_width():
				if shadow.get_pixel(x, y).a > 0.0:
					shadow.set_pixel(x, y, Color.BLACK)
		assert_int(Support.pieces(shadow)).override_failure_message(String(id)).is_equal(1)


func test_each_reads_apart_from_every_other_building_at_32_px_in_greyscale() -> void:
	var masks: Dictionary[StringName, Image] = {}
	for sheet: IsoSheetDef in _index.sheets:
		if sheet.category == &"bld":
			masks[sheet.art_id] = Support.mask_32(
				Support.default_picture(sheet, 6 if sheet.faction == &"fossil" else 10)
			)
	assert_int(masks.size()).is_equal(26)
	for id: StringName in IDS:
		var ink: int = 0
		for y: int in 32:
			for x: int in 32:
				ink += int(masks[id].get_pixel(x, y).a > 0.5)
		assert_float(float(ink) / 1024.0).override_failure_message("%s fills" % id).is_greater(0.1)
		for other: StringName in masks:
			if other == id:
				continue
			var overlap: float = Support.overlap(masks[id], masks[other])
			(
				assert_float(overlap)
				. override_failure_message("%s against %s: %.2f" % [id, other, overlap])
				. is_less(MAX_OVERLAP)
			)


## True when `at` (a footprint point, its centre at the origin) lies in a pad's zone round `pad`.
func _in_pad_zone(faction: StringName, at: Vector2, pad: Vector2) -> bool:
	if faction == &"renew":
		return at.distance_to(pad) < PAD_CLEAR[faction]
	return absf(at.x - pad.x) < PAD_CLEAR[faction] and absf(at.y - pad.y) < PAD_CLEAR[faction]


## The 12 directions round a pad's ring at `offset`: a circle for the Glide Deck, three points a
## side of a square for the Flight Yard.
func _ring_points(faction: StringName, offset: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	if faction == &"renew":
		for step: int in 12:
			var angle: float = TAU * step / 12.0
			points.append(Vector2(cos(angle), sin(angle)) * offset)
		return points
	for side: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
		for along: float in [-0.6, 0.0, 0.6]:
			points.append((side + Vector2(-side.y, side.x) * along) * offset)
	return points


## True when at least `RING_SEEN` of 12 points round the pad's ring at `at` (the footprint's centre
## at the origin) show the team key (weight over 0.5, opaque) within 1 px of where one of its
## `RING_OFFSETS` projects.
func _ring_shows(picture: Image, faction: StringName, at: Vector2) -> bool:
	var source: Vector3 = TeamRecolour.albedo(TeamRecolour.SENTINEL_MID)
	var rings: Array[Array] = []
	for offset: float in RING_OFFSETS[faction]:
		rings.append(_ring_points(faction, offset))
	var seen: int = 0
	for step: int in 12:
		var keyed: bool = false
		for ring: Array in rings:
			var flat: Vector2 = at + ring[step]
			var point: Vector3 = Vector3(flat.x, flat.y, RING_Z[faction])
			var centre: Vector2i = (
				Support.GROUND_POINT + Vector2i(ArtRender.project(point) * Support.SCALE)
			)
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var pixel: Color = picture.get_pixel(centre.x + dx, centre.y + dy)
					var weight: float = TeamRecolour.key_weight(
						TeamRecolour.to_linear(pixel.r),
						TeamRecolour.to_linear(pixel.g),
						TeamRecolour.to_linear(pixel.b),
						source
					)
					keyed = keyed or (pixel.a > 0.95 and weight > 0.5)
		seen += int(keyed)
	return float(seen) / 12.0 >= RING_SEEN
