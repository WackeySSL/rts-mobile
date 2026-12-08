extends GdUnitTestSuite
## The two space centres (plan row P236, ADR 0036 section 11 and section 15, STYLE.md "The space
## centres"): the Derrick League's Skyrig (`fossil_space`) and the Lumen Accord's Zenith
## (`renew_space`), each a 3 x 3 model with an `anim` part and a KRITISK picture, and no SKADET
## picture (ADR 0034). The Skyrig's `anim` is a lift; since 2026-12-07 (Michael: grounded buildings
## that show what they do) the Zenith is the satellite's ground station and its `anim` is the large
## dish slewing on its pedestal. It pins what the art row promises: the model and the sheet's parts,
## the canvas of every frame and its anchor at the back corner, the height of Spec 05, the team
## share, the lift (every frame its own picture, one rise and one fall, steps of at most 0.37 tile,
## resting on something, clear of the beam or the crown above), shape sample points in the
## pictures, the open gantry and the plain tower (no spire, STYLE.md "Palette per faction"), the
## KRITISK picture, the silhouettes at 32 px in greyscale against every other building, the
## emitters, the bake and the guide. That the bytes equal a fresh run is test_artgen.gd; the pages
## of the atlas are in tests/view/test_iso_atlas_budget.gd; the Build page lists the models by
## itself.

const STYLE_PATH: String = "res://assets/art/STYLE.md"
const MODEL: String = "res://assets/art/models/%s/%s.tres"
const Support: GDScript = preload("res://tests/art/building_picture_support.gd")
const IDS: Array[StringName] = [&"fossil_space", &"renew_space"]
const FACTION: Dictionary[StringName, StringName] = {
	&"fossil_space": &"fossil", &"renew_space": &"renew"
}
## The default view's direction of each faction (Spec 04), which only the other buildings need.
const VIEW_DIR: Dictionary[StringName, int] = {&"fossil": 6, &"renew": 10}
## Hull canvas (w, h), the anchor's y, shadow canvas (w, h), lift canvas (w, h), KRITISK patch
## canvas (w, h), its cut row and the shadow's anchor (x, y). Run `bash scripts/gen-art.sh`
## and read the sheets when the art
## changes on purpose.
const CANVAS: Dictionary[StringName, Array] = {
	&"fossil_space": [384, 438, 246, 456, 230, 88, 272, 378, 368, 392, 228, 19],
	&"renew_space": [384, 366, 174, 548, 230, 132, 280, 378, 346, 343, 227, 19],
}
## The lift: frames, `anim_ms`, how far up it goes in tiles, the group it moves, the height it rests
## at (the top of a primitive under it) and the height of the member above it (the Skyrig's beam,
## the Zenith's crown), which it never reaches.
const LIFT: Dictionary[StringName, Array] = {&"fossil_space": [16, 150, 1.55, &"lift", 0.48, 3.32]}
## The `anim` of each: frames and `anim_ms` (the Zenith's dish slews, the Skyrig's pod lifts).
const ANIM: Dictionary[StringName, Array] = {&"fossil_space": [16, 150], &"renew_space": [12, 200]}
## The Zenith's dish: its group, the pivot of the turn about z (the mount on the lab roof), the most
## it turns, the least and most a turn changes between two frames, and the pedestal top it rests on.
const DISH_GROUP: StringName = &"dish"
const DISH_PIVOT: Vector3 = Vector3(-0.4, -0.35, 2.15)
const DISH_PEAK: float = 30.0
const DISH_STEP: float = 8.0
const DISH_REST: float = 1.92
const MAX_STEP: float = 0.37  ## Tiles a lift moves between two frames at most (14 px at zoom 1).
const HEIGHT_BAND: Vector2 = Vector2(80.0, 150.0)  ## Spec 05, a superweapon building.
const SHARE: Dictionary[StringName, Vector2] = {
	&"fossil": Vector2(0.07, 0.13), &"renew": Vector2(0.065, 0.125)
}
const SUPPORT: String = "res://tests/art/artgen_v5_support.gd"
const REST_PENETRATION: float = 0.05  ## Tiles a fallen piece may sink into what holds it.
const REST_GAP: float = 0.12  ## Tiles: a fallen piece touches what holds it within this.
const MAX_OVERLAP: float = 0.8  ## Against every other building at 32 px, intersection over union.
const OPEN_MEAN: float = 0.25  ## The Skyrig's members cover this share of their box at most.

var _index: IsoIndex = null


func before() -> void:
	_index = load(IsoIndex.PATH) as IsoIndex


func test_each_model_is_a_3x3_building_of_its_faction_with_one_silhouette_line() -> void:
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		assert_object(model).override_failure_message("%s" % id).is_not_null()
		assert_array(Array(model.problems())).override_failure_message("%s" % id).is_empty()
		assert_str(String(model.art_id)).is_equal(String(id))
		assert_str(String(model.faction)).override_failure_message("%s" % id).is_equal(
			String(FACTION[id])
		)
		assert_str(String(model.category)).is_equal("bld")
		assert_int(model.footprint).override_failure_message("%s" % id).is_equal(3)
		assert_bool(model.silhouette.contains("\n")).is_false()
		assert_int(model.silhouette.length()).is_greater(90)
		assert_bool(model.silhouette.ends_with(".")).is_true()


func test_a_sheet_has_a_body_a_lift_a_kritisk_patch_and_a_shadow_and_no_skadet_picture() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		var model: ArtModel = _model(id)
		assert_object(sheet).override_failure_message("%s" % id).is_not_null()
		# ADR 0034: the generator writes no `dmg1`; the SKADET picture is the intact one.
		assert_array(Array(sheet.parts)).override_failure_message("%s" % id).is_equal(
			["hull", "anim", "dmg2", "shadow"]
		)
		assert_array(Array(sheet.counts)).is_equal([1, 1, 1, 1])
		assert_array(Array(sheet.frames)).is_equal([1, ANIM[id][0], 1, 1])
		assert_array(model.damage_parts()).is_equal([&"dmg2"])
		assert_bool(sheet.has_part(&"dmg1")).is_false()
		(
			assert_bool(FileAccess.file_exists(sheet.path(&"hull", -1).replace("hull", "dmg1")))
			. is_false()
		)
		assert_int(sheet.anim_ms).is_equal(ANIM[id][1])
		assert_str(String(model.anim_kritisk)).is_equal("hide")  # The lift and the dish are gone.
		assert_int(sheet.cuts.size()).is_equal(2)
		assert_int(sheet.cuts[0]).is_equal(0)  # No dmg1 patch: its cut says "nothing".
		for path: String in [sheet.path(&"hull", -1), sheet.path(&"shadow", -1), sheet.icon]:
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
			assert_bool(FileAccess.file_exists(path + ".import")).is_true()
		assert_bool(FileAccess.file_exists(sheet.path(&"dmg2", -1))).is_true()
		# A pre-rendered building has a PNG card (ADR 0053 section 5).
		assert_str(sheet.icon).ends_with("item_%s.%s" % [id, "png" if sheet.png else "svg"])


func test_every_canvas_and_anchor_is_pinned_and_the_anchor_is_the_back_corner() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		var want: Array = CANVAS[id]
		var hull: Vector2i = sheet.frame_size(&"hull")
		var shadow: Vector2i = sheet.frame_size(&"shadow")
		var lift: Vector2i = sheet.frame_size(&"anim")
		var patch: Vector2i = sheet.frame_size(&"dmg2")
		(
			assert_array(
				[
					hull.x,
					hull.y,
					sheet.anchor(&"hull").y,
					shadow.x,
					shadow.y,
					lift.x,
					lift.y,
					patch.x,
					patch.y,
					sheet.cuts[1],
					sheet.anchor(&"shadow").x,
					sheet.anchor(&"shadow").y
				]
			)
			. override_failure_message("%s canvas" % id)
			. is_equal(want)
		)
		assert_int(hull.x).is_equal(384)
		for part: StringName in [&"hull", &"shadow", &"dmg2"]:
			var anchor: Vector2i = sheet.anchor(part)
			if part == &"hull":
				assert_int(anchor.x).is_equal(192)
			assert_vector(Vector2(sheet.origin(part) - anchor)).is_equal(Vector2(0, 96))
			var size: Vector2i = sheet.frame_size(part)
			if sheet.png:  # A pre-rendered frame is its canvas at its part's factor (ADR 0053).
				size = Vector2i((Vector2(size) * IsoAtlas.part_factor(part)).round())
			assert_str(Support.svg_size(sheet.path(part, -1))).is_equal("%d %d" % [size.x, size.y])
		# The lift's anchor is the footprint's centre, as every `anim` part's.
		assert_vector(Vector2(sheet.anchor(&"anim"))).is_equal(Vector2(sheet.origin(&"anim")))
		# The shadow falls to the south-east, so it reaches at least as far east as the body.
		assert_int(shadow.x - sheet.anchor(&"shadow").x).is_greater_equal(
			hull.x - sheet.anchor(&"hull").x
		)
		# The patch reaches its cut row and the overlap under it, inside the body's canvas.
		assert_int(sheet.cuts[1] + 4).is_less_equal(hull.y)


func test_each_space_centre_is_as_tall_as_spec_05_says_with_its_lift_at_rest() -> void:
	for id: StringName in IDS:
		var top: float = Support.top(_model(id)) * Support.Z_PX
		(
			assert_float(top)
			. override_failure_message(
				"%s is %.0f px tall, the band is %s" % [id, top, HEIGHT_BAND]
			)
			. is_between(HEIGHT_BAND.x, HEIGHT_BAND.y)
		)


func test_the_team_share_of_the_default_view_is_about_a_tenth_in_every_frame_of_the_lift() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _index.sheet(id)
		if sheet.png:
			continue  # Exact SVG key tones; a PNG's share is the coverage gate (ADR 0053, P644b).
		for frame: int in sheet.frame_count(&"anim"):
			var picture: Image = Support.default_picture(sheet, VIEW_DIR[FACTION[id]], frame)
			var share: float = Support.team_share(picture, FACTION[id])
			(
				assert_float(share)
				. override_failure_message("%s frame %d team share %.3f" % [id, frame, share])
				. is_between(SHARE[FACTION[id]].x, SHARE[FACTION[id]].y)
			)


## A lift is a shift of one group: frame 0 at rest, one rise to the top and one fall, every frame
## its own picture, no step above `MAX_STEP`, the loop's last frame as near to the first.
func test_a_lift_rises_once_falls_once_and_every_frame_is_a_picture_of_its_own() -> void:
	for id: StringName in LIFT:
		var model: ArtModel = _model(id)
		var frames: int = LIFT[id][0]
		assert_int(model.pose_frames(&"anim")).is_equal(frames)
		assert_bool(model.pose_moves(&"anim", 0).is_empty()).is_true()
		var rise: Array[float] = []
		for frame: int in frames:
			var moves: Array[ArtMove] = model.pose_moves(&"anim", frame)
			var z: float = 0.0
			for move: ArtMove in moves:
				assert_str(String(move.kind)).is_equal("shift")
				assert_str(String(move.group)).is_equal(String(LIFT[id][3]))
				assert_float(move.shift.x).is_equal(0.0)
				assert_float(move.shift.y).is_equal(0.0)
				z += move.shift.z
			rise.append(z)
		var peak: int = frames / 2
		assert_float(rise[peak]).is_equal_approx(LIFT[id][2], 0.001)
		for frame: int in frames:
			var next: int = (frame + 1) % frames
			var step: float = absf(rise[next] - rise[frame])
			(
				assert_float(step)
				. override_failure_message("%s frame %d to %d moves %.3f" % [id, frame, next, step])
				. is_less_equal(MAX_STEP)
			)
			assert_float(rise[frame]).is_between(0.0, LIFT[id][2] + 0.001)
			if frame < peak:
				assert_float(rise[next]).override_failure_message("%s rise" % id).is_greater(
					rise[frame]
				)
			elif frame < frames - 1:
				assert_float(rise[next]).override_failure_message("%s fall" % id).is_less(
					rise[frame]
				)
		var sheet: IsoSheetDef = _index.sheet(id)
		var texts: Dictionary[String, int] = {}
		for frame: int in frames:
			var path: String = sheet.path(&"anim", -1, frame)
			# A PNG is bytes, not text: its hash tells two frames apart.
			var text: String = (
				FileAccess.get_sha256(path) if sheet.png else FileAccess.get_file_as_string(path)
			)
			assert_bool(text.is_empty()).is_false()
			(
				assert_bool(texts.has(text))
				. override_failure_message(
					"%s: frame %d is frame %d" % [id, frame, texts.get(text, -1)]
				)
				. is_false()
			)
			texts[text] = frame


## The lift stands on something at rest and stays clear of what is above it at the top.
func test_a_lift_rests_on_something_and_never_touches_what_is_above_it() -> void:
	for id: StringName in LIFT:
		var model: ArtModel = _model(id)
		var lowest: float = INF
		var highest: float = 0.0
		for prim: ArtPrim in model.frame_prims(&"anim", 0):
			lowest = minf(lowest, prim.aabb().position.z)
		for prim: ArtPrim in model.frame_prims(&"anim", LIFT[id][0] / 2):
			highest = maxf(highest, prim.aabb().end.z)
		assert_float(lowest).override_failure_message("%s rest" % id).is_equal_approx(
			LIFT[id][4], 0.005
		)
		var held: bool = false
		var ceiling: bool = false
		for prim: ArtPrim in model.primitives(&"hull"):
			var box: AABB = prim.aabb()
			held = held or absf(box.end.z - lowest) < 0.011
			ceiling = ceiling or absf(box.position.z - LIFT[id][5]) < 0.011
		assert_bool(held).override_failure_message("%s: nothing under the lift" % id).is_true()
		assert_bool(ceiling).override_failure_message("%s: nothing above it" % id).is_true()
		(
			assert_float(highest)
			. override_failure_message("%s: the lift reaches %.2f" % [id, highest])
			. is_less(LIFT[id][5])
		)


## The Zenith's dish slews: frame 0 at rest, a slow turn out to `DISH_PEAK` degrees and a slower
## one home (no two frames the same picture, no step above `DISH_STEP`), every move a turn of the
## dish about the vertical axis through its mount, and the dish stands on its pedestal.
func test_the_zenith_dish_slews_out_and_home_on_its_pedestal() -> void:
	var model: ArtModel = _model(&"renew_space")
	var frames: int = ANIM[&"renew_space"][0]
	assert_int(model.pose_frames(&"anim")).is_equal(frames)
	assert_bool(model.pose_moves(&"anim", 0).is_empty()).is_true()
	var angle: Array[float] = []
	for frame: int in frames:
		var turned: float = 0.0
		for move: ArtMove in model.pose_moves(&"anim", frame):
			assert_str(String(move.kind)).is_equal("turn")
			assert_str(String(move.group)).is_equal(String(DISH_GROUP))
			assert_int(move.axis).is_equal(2)
			assert_vector(move.pivot).is_equal_approx(DISH_PIVOT, Vector3(0.001, 0.001, 0.001))
			turned += move.degrees
		angle.append(turned)
	var peak: int = angle.find(angle.max())
	assert_float(angle[peak]).is_equal_approx(DISH_PEAK, 0.001)
	for frame: int in frames:
		var next: int = (frame + 1) % frames
		(
			assert_float(absf(angle[next] - angle[frame]))
			. override_failure_message("frame %d to %d" % [frame, next])
			. is_less_equal(DISH_STEP)
		)
		assert_float(angle[frame]).is_between(0.0, DISH_PEAK + 0.001)
		if frame < peak:
			assert_float(angle[next]).is_greater(angle[frame])
		elif frame < frames - 1:
			assert_float(angle[next]).is_less(angle[frame])
	# The turn out (peak frames) is faster than the way home: the loop is not a mirror.
	assert_int(peak).is_less(frames - peak)
	# The dish's lowest primitive at rest is the hub on the pedestal's top, and the pedestal is there.
	var lowest: float = INF
	for prim: ArtPrim in model.frame_prims(&"anim", 0):
		lowest = minf(lowest, prim.aabb().position.z)
	assert_float(lowest).is_equal_approx(DISH_REST, 0.005)
	var held: bool = false
	for prim: ArtPrim in model.primitives(&"hull"):
		held = held or (prim.group == &"ped" and absf(prim.aabb().end.z - DISH_REST) < 0.011)
	assert_bool(held).override_failure_message("nothing under the dish").is_true()


## Sample points of the pictures: the pod rises out of the Skyrig's pad into the gantry's frame, the
## beam crosses its top and the frame is open between the rails; the Zenith's collar rides from the
## shaft's foot to its middle and its crown stands on the top.
func test_sample_points_of_the_pictures_are_where_the_models_put_them() -> void:
	var sky: ArtModel = _model(&"fossil_space")
	var sky_hull: Array[ArtRender.Poly] = _polys(sky, &"hull", 0)
	var sky_low: Array[ArtRender.Poly] = _polys(sky, &"anim", 0)
	var sky_high: Array[ArtRender.Poly] = _polys(sky, &"anim", 8)
	assert_bool(_ink(sky_hull, Vector3(-0.9, 0.0, 3.4))).override_failure_message("beam").is_true()
	(
		assert_bool(_ink(sky_hull, Vector3(-0.9, 0.0, 2.2)))
		. override_failure_message("opening")
		. is_false()
	)
	(
		assert_bool(_ink(sky_hull, Vector3(-0.76, -0.78, 2.5)))
		. override_failure_message("post")
		. is_true()
	)
	(
		assert_bool(_ink(sky_low, Vector3(-0.9, 0.0, 0.9)))
		. override_failure_message("pod at rest")
		. is_true()
	)
	(
		assert_bool(_ink(sky_low, Vector3(-0.9, 0.0, 2.45)))
		. override_failure_message("rest, high")
		. is_false()
	)
	(
		assert_bool(_ink(sky_high, Vector3(-0.9, 0.0, 2.45)))
		. override_failure_message("pod at top")
		. is_true()
	)
	(
		assert_bool(_ink(sky_high, Vector3(-0.9, 0.0, 0.9)))
		. override_failure_message("top, low")
		. is_false()
	)
	var zen: ArtModel = _model(&"renew_space")
	var zen_hull: Array[ArtRender.Poly] = _polys(zen, &"hull", 0)
	var zen_rest: Array[ArtRender.Poly] = _polys(zen, &"anim", 0)
	var zen_turned: Array[ArtRender.Poly] = _polys(zen, &"anim", 4)
	var horn: Vector3 = Vector3(0.75, -0.35, 2.15)  # The feed horn at the end of the boom.
	(
		assert_bool(_ink(zen_hull, Vector3(-0.4, -0.35, 1.7)))
		. override_failure_message("pedestal")
		. is_true()
	)
	(
		assert_bool(_ink(zen_hull, Vector3(1.15, -0.95, 3.2)))
		. override_failure_message("mast")
		. is_true()
	)
	assert_bool(_ink(zen_hull, horn)).override_failure_message("no dish in the hull").is_false()
	assert_bool(_ink(zen_rest, horn)).override_failure_message("horn at rest").is_true()
	assert_bool(_ink(zen_turned, horn)).override_failure_message("horn turned away").is_false()
	(
		assert_bool(_ink(zen_turned, Vector3(0.6, 0.2, 2.15)))
		. override_failure_message("horn turned")
		. is_true()
	)


## The Skyrig is an open gantry (STYLE.md "Palette per faction": a tall structure is a lattice,
## never a solid spire): between its deck and its beam the members cover little of the box they
## stand in.
func test_the_skyrig_is_an_open_gantry_with_a_clear_opening_between_two_posts() -> void:
	var model: ArtModel = _model(&"fossil_space")
	var sum: float = 0.0
	var levels: int = 0
	var z: float = 0.8
	while z <= 3.2:
		var cover: float = Support.cross_section(model, z)
		assert_float(cover).override_failure_message("cover at %.1f" % z).is_less(0.4)
		sum += cover
		levels += 1
		z += 0.2
	assert_float(sum / levels).override_failure_message("mean cover").is_less(OPEN_MEAN)
	# Four posts' legs stand tall, and a beam as wide as the opening lies across their tops.
	var legs: int = 0
	var beam: float = 0.0
	for prim: ArtPrim in model.primitives(&"hull"):
		if prim.shape == &"box" and prim.size.z > 1.0 and prim.size.x < 0.2 and prim.size.y < 0.2:
			legs += 1
		if prim.group == &"beam" and prim.material == &"steel":
			beam = maxf(beam, prim.size.y)
	assert_int(legs).is_greater_equal(4)
	assert_float(beam).is_greater(1.9)
	assert_bool(model.silhouette.contains("open")).is_true()


## The Zenith is a grounded control centre and no spire, no tower and nothing of a spacecraft
## (CLAUDE.md Legal; STYLE.md "Palette per faction", "Grounded Facet buildings"): low blocks with
## glass ribbons and team bands, a lattice mast and a dish. No four-sided tapered prism, no round
## drum taller than a metre; the tallest member is the mast, thin, with a mint lamp; the dish is a
## large frustum with a face disc and a boom with a horn.
func test_the_zenith_is_a_grounded_control_centre_with_a_mast_and_a_large_dish() -> void:
	var model: ArtModel = _model(&"renew_space")
	var top: float = 0.0
	var glass: int = 0
	var bands: int = 0
	var blocks: int = 0
	for prim: ArtPrim in model.primitives(&"hull"):
		(
			assert_bool(prim.shape == &"prism" and prim.sides == 4)
			. override_failure_message(prim.line)
			. is_false()
		)
		if prim.shape == &"prism":
			assert_float(prim.size.z).override_failure_message(prim.line).is_less(1.0)
		if prim.damage == 0:
			top = maxf(top, prim.aabb().end.z)
			glass += int(prim.material == &"glass")
			bands += int(prim.material == &"team")
			blocks += int(prim.shape == &"box" and prim.size.x >= 1.3 and prim.size.z >= 0.2)
	assert_float(top).is_between(3.2, 3.6)  # The mast, no taller than the band of Spec 05.
	assert_int(glass).is_greater_equal(3)
	assert_int(bands).is_greater_equal(4)
	assert_int(blocks).is_greater_equal(4)  # A lab wing and an office block, in storeys.
	# The dish: a frustum wider than a tile and a quarter on its face, a disc on it and a boom.
	var bowl: ArtPrim = null
	var face: float = 0.0
	var boom: bool = false
	for prim: ArtPrim in model.primitives(&"anim"):
		if prim.shape == &"prism" and prim.axis == 0 and prim.taper > 1.5:
			bowl = prim
		if prim.shape == &"prism" and prim.axis == 0 and prim.material == &"bluegrey":
			face = prim.size.y
		boom = boom or prim.shape == &"rod"
	assert_object(bowl).override_failure_message("no bowl").is_not_null()
	assert_float(bowl.size.y * bowl.taper).is_between(1.2, 1.6)
	assert_float(face).is_between(1.1, 1.4)
	assert_bool(boom).is_true()


## KRITISK: the Skyrig loses the top of its right post and its rails and its beam sags; the Zenith's
## upper drums and crown lie beside the tower. The picture differs from the intact one where the
## model says, and at no point of the intact picture the stage keeps is the damage a hole.
func test_the_kritisk_pictures_break_the_top_of_each_tower() -> void:
	var sky: ArtModel = _model(&"fossil_space")
	var sky_intact: Array[ArtRender.Poly] = _polys(sky, &"hull", 0)
	var sky_broken: Array[ArtRender.Poly] = ArtGen.stage_polys(sky, 2)
	assert_bool(_ink(sky_intact, Vector3(-0.76, -0.78, 2.5))).is_true()
	assert_bool(_ink(sky_broken, Vector3(-0.76, -0.78, 2.5))).is_false()
	assert_bool(_ink(sky_broken, Vector3(-0.76, 0.78, 2.5))).is_true()  # The left post stands.
	assert_bool(_ink(sky_intact, Vector3(-0.9, -0.9, 3.4))).is_true()
	assert_bool(_ink(sky_broken, Vector3(-0.9, -0.9, 3.4))).is_false()  # The beam's end sagged.
	var zen: ArtModel = _model(&"renew_space")
	var zen_intact: Array[ArtRender.Poly] = _polys(zen, &"hull", 0)
	var zen_broken: Array[ArtRender.Poly] = ArtGen.stage_polys(zen, 2)
	assert_bool(_ink(zen_intact, Vector3(-0.4, -0.35, 1.7))).is_true()
	# The pedestal is gone (its ray would still hit the roof under it, so look at the stage's
	# primitives, not at one pixel).
	for prim: ArtPrim in zen.damage_prims(2):
		assert_str(String(prim.group)).override_failure_message(prim.line).is_not_equal("ped")
	assert_bool(_ink(zen_intact, Vector3(1.15, -0.95, 3.2))).is_true()
	assert_bool(_ink(zen_broken, Vector3(1.15, -0.95, 3.2))).is_false()  # The mast's top bent over.
	assert_bool(_ink(zen_broken, Vector3(0.45, 0.7, 0.4))).is_true()  # The office block stands.


func test_each_default_view_reads_apart_from_every_other_building_at_32_px_in_greyscale() -> void:
	var masks: Dictionary[StringName, Image] = {}
	for path: String in ArtGen.model_paths():
		var model: ArtModel = load(path) as ArtModel
		if model.category == &"bld":
			masks[model.art_id] = Support.mask_32(
				Support.default_picture(_index.sheet(model.art_id), VIEW_DIR[model.faction])
			)
	assert_int(masks.size()).is_equal(26)
	for id: StringName in IDS:
		var mask: Image = masks[id]
		var ink: int = 0
		for y: int in 32:
			for x: int in 32:
				ink += int(mask.get_pixel(x, y).a > 0.5)
		# A body, not a thread: the silhouette fills a fifth of its 32 px page at least.
		assert_float(float(ink) / 1024.0).override_failure_message("%s fills" % id).is_greater(0.2)
		(
			assert_int(Support.pieces(mask.duplicate()))
			. override_failure_message("%s" % id)
			. is_less_equal(3)
		)
		for other: StringName in masks:
			if other == id:
				continue
			var overlap: float = Support.overlap(mask, masks[other])
			(
				assert_float(overlap)
				. override_failure_message("%s and %s overlap %.2f" % [id, other, overlap])
				. is_less(MAX_OVERLAP)
			)


func test_the_emitters_are_the_damage_points_and_a_launch_point_at_the_beam_or_the_dish() -> void:
	for id: StringName in IDS:
		var model: ArtModel = _model(id)
		var kinds: Array = model.emitter_list().map(func(e: Array) -> StringName: return e[0])
		assert_bool(kinds.has(&"launch")).override_failure_message("%s" % id).is_true()
		var typed: int = 0
		for kind: StringName in ArtModel.DAMAGE_POINTS:
			typed += kinds.count(kind)
		assert_int(typed).is_between(2, 4)
		for emitter: Array in model.emitter_list():
			if emitter[0] == &"launch":
				if id == &"fossil_space":  # Above the top of the hull's body, at the gantry.
					assert_float(emitter[1].z).is_greater(3.4)
				else:  # The middle of the dish's face at rest.
					assert_vector(emitter[1]).is_equal_approx(
						Vector3(0.07, -0.35, 2.15), Vector3(0.001, 0.001, 0.001)
					)


## Both models are on the match's page: a bake of the two sheets for one player of each faction has
## a region for every part, in the faction's own slot, the shadow on page 2 and no `dmg1`.
func test_a_bake_of_the_two_sheets_holds_every_part_on_its_page_and_no_skadet_patch() -> void:
	var sheets: Array[IsoSheetDef] = []
	for id: StringName in IDS:
		sheets.append(_index.sheet(id))
	var players: Array[IsoPlayerArt] = []
	for faction: StringName in [&"fossil", &"renew"]:
		var key: PackedStringArray = (
			(load(WorldSort.FACTION_FILE % faction) as FactionDef).key_triad
		)
		players.append(IsoPlayerArt.make(faction, key, key))
	var atlas: IsoAtlas = IsoAtlas.build(sheets, players, 0.25)
	assert_bool(atlas.is_empty()).is_false()
	for slot: int in 2:
		var id: StringName = IDS[slot]
		for part: StringName in [&"hull", &"dmg2", &"shadow"]:
			(
				assert_bool(atlas.region(id, part, -1, slot).has_area())
				. override_failure_message("%s %s" % [id, part])
				. is_true()
			)
		for frame: int in ANIM[id][0]:
			(
				assert_bool(atlas.frame_region(atlas.base(id, &"anim", -1, slot), frame).has_area())
				. is_true()
			)
		assert_int(atlas.base(id, &"dmg1", -1, slot)).is_equal(-1)
		assert_object(atlas.texture_for(&"shadow")).is_not_same(atlas.texture_for(&"hull"))


## STYLE.md says what these two are: their silhouette lines, their files and their rules.
func test_the_style_guide_names_the_two_space_centres_their_lifts_and_the_rules() -> void:
	var style: String = FileAccess.get_file_as_string(STYLE_PATH)
	var start: int = style.find("### The space centres (P236)")
	assert_int(start).is_greater(-1)
	var section: String = style.substr(start, style.find("\n## ", start + 1) - start)
	for id: StringName in IDS:
		assert_str(section).override_failure_message("%s" % id).contains(_model(id).silhouette)
		assert_str(section).contains("`%s`" % id)
	var flat: String = section.replace("\n", " ")
	for line: String in [
		"Skyrig",
		"Zenith",
		"no `dmg1`",
		"ADR 0034",
		"lift",
		"back corner",
		"no spire",
		"open gantry",
		"Spec 05",
	]:
		assert_str(flat).override_failure_message(line).contains(line)


## What KRITISK moves comes to rest on something that stays (`_rest_problems`), for both models.
func test_kritisk_debris_rests_on_a_surface() -> void:
	for id: StringName in IDS:
		var problems: Array[String] = _rest_problems(_model(id))
		assert_array(problems).override_failure_message("%s: %s" % [id, problems]).is_empty()


## The rule finds a Zenith whose mast top hangs in the air beside the mast (shifted off it with
## nothing under it), so the test above would have stopped it; the final pose passes it.
func test_the_rest_rule_stops_a_piece_that_floats_beside_the_mast() -> void:
	var floating: ArtModel = _model(&"renew_space").duplicate() as ArtModel
	var poses: PackedStringArray = PackedStringArray()
	for line: String in floating.poses:
		poses.append(
			line.replace("mast_up turn y -45 1.15 -0.95 1.9", "mast_up shift 0.6 0.45 -0.2")
		)
	assert_bool(poses == floating.poses).is_false()
	floating.poses = poses
	var problems: Array[String] = _rest_problems(floating)
	assert_array(problems).override_failure_message("a floating pose passes").is_not_empty()
	assert_array(_rest_problems(_model(&"renew_space"))).is_empty()


## What is wrong with the pieces a stage-2 pose moves, one text per moved group. A group that
## shifts or turns must have its lowest point within `REST_GAP` above (or at most a hand's width
## into) the top of a box no pose moved that it overlaps in x and y: it lies on it. A group that
## only turns hangs from its hinge: the pivot lies in (or within `REST_GAP` of) a box that stays.
func _rest_problems(model: ArtModel) -> Array[String]:
	var found: Array[String] = []
	var intact: Dictionary[int, AABB] = {}
	for prim: ArtPrim in model.primitives(&"hull"):
		if prim.damage == 0:
			intact[prim.key()] = prim.aabb()
	var fixed: Array[AABB] = []
	var groups: Dictionary[StringName, Array] = {}
	for prim: ArtPrim in model.damage_prims(2):
		if intact.has(prim.key()) and not prim.aabb().is_equal_approx(intact[prim.key()]):
			if not groups.has(prim.group):
				groups[prim.group] = []
			groups[prim.group].append(prim.aabb())
		else:
			fixed.append(prim.aabb())
	if groups.is_empty():
		found.append("nothing moves")
	for group: StringName in groups:
		var moves: Array[ArtMove] = []
		for move: ArtMove in model.pose_moves(&"dmg2", 0):
			if move.group == group:
				moves.append(move)
		var turns_only: bool = not moves.is_empty()
		for move: ArtMove in moves:
			turns_only = turns_only and move.kind == &"turn"
		var held: bool = false
		if turns_only:
			for move: ArtMove in moves:
				for box: AABB in fixed:
					held = held or box.grow(REST_GAP).has_point(move.pivot)
		else:
			var lowest: AABB = groups[group][0]
			for box: AABB in groups[group]:
				if box.position.z < lowest.position.z:
					lowest = box
			for box: AABB in fixed:
				var top: float = box.end.z
				var overlaps: bool = (
					box.position.x < lowest.end.x
					and box.end.x > lowest.position.x
					and box.position.y < lowest.end.y
					and box.end.y > lowest.position.y
				)
				held = (
					held
					or (
						overlaps
						and lowest.position.z - top <= REST_GAP
						and top - lowest.position.z <= REST_PENETRATION
					)
				)
		if not held:
			found.append("group %s does not rest on anything" % group)
	return found


## The KRITISK picture keeps a share of its team colour in the band the other buildings pass
## (`SHARE_BANDS[1]`). SKADET has no picture of its own here (ADR 0034), so only stage 2 is read.
func test_the_kritisk_picture_keeps_its_team_colour_in_the_band() -> void:
	var support: GDScript = load(SUPPORT) as GDScript
	var band: Vector2 = support.SHARE_BANDS[1]
	for id: StringName in IDS:
		var share: float = support.key_share(_model(id), 2)
		(
			assert_float(share)
			. override_failure_message("%s stage 2 key share %.2f, not in %s" % [id, share, band])
			. is_between(band.x, band.y)
		)


func _model(id: StringName) -> ArtModel:
	return load(MODEL % [FACTION[id], id]) as ArtModel


## The polygons of one picture of `model`: its body, or frame `frame` of its lift.
func _polys(model: ArtModel, part: StringName, frame: int) -> Array[ArtRender.Poly]:
	return ArtRender.render(model.frame_prims(part, frame), 0.0, model.faction)


func _ink(polys: Array[ArtRender.Poly], point: Vector3) -> bool:
	return ArtDamage.inked(polys, ArtRender.project(point))
