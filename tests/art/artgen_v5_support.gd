extends RefCounted
## What the generator v5a suites share (plan row P163, ADR 0029 section 5): a crafted building with
## the two damage poses, and the key-share raster test that P158a and P158b run on the real
## buildings. Not a test suite (no GdUnitTestSuite base).

## The key-share bands of ADR 0029 section 5: the share of the intact picture's team colour that is
## still team colour at SKADET and KRITISK (the sheet's 70 % and 35 %, with room). SKADET's band is
## kept for the stage index only: it shows the intact picture now (ADR 0034). KRITISK's is 0.20 to
## 0.50, restored by row 114c (it was 0.15 to 0.55 from 2026-11-25 until every building was
## pre-rendered), and it holds for every direction of a turning head, worst case (ADR 0029
## amendment, Michael 2026-12-08). With the 30 % floor of TEAM_SHARE (ADR 0050 amendment A3, A7)
## that leaves at least 6 % of the intact picture in team colour on a wreck.
const SHARE_BANDS: Array[Vector2] = [Vector2(0.55, 0.85), Vector2(0.20, 0.50)]
const DIRS: int = 16  ## The directions of a head.
const SCALE: float = 0.5  ## The 2x art at zoom 1.
const MIN_ALPHA: float = 0.5  ## A pixel more transparent than this is not ink.
## The crafted building: a body, a tower that carries the beacon, a stack, four team panels, a
## seated mast, and an interior and a slab for the stages.
const PRIMS: Array[String] = [
	"box hull concrete 0 0 0 1.6 1.6 1.0 group=body",
	"box hull steel -0.4 -0.4 1.0 0.3 0.3 0.8 group=tower",
	"box hull rust 0.4 0.4 1.0 0.2 0.2 0.4 group=stack",
	"box hull team -0.6 0.85 0 0.3 0.1 0.3 group=t1",
	"box hull team -0.2 0.85 0 0.3 0.1 0.3 group=t2",
	"box hull team 0.2 0.85 0 0.3 0.1 0.3 group=t3",
	"box hull team 0.6 0.85 0 0.3 0.1 0.3 group=t4",
	"box hull iron 0.4 -0.4 1.0 0.1 0.1 0.4 group=mount",
	"box anim lamp -0.4 -0.4 1.8 0.1 0.1 0.1 group=beacon",
	"box hull interior 0.0 0.2 0.9 0.4 0.4 0.3 group=rooms damage=1",
	"box hull slab 0.3 -0.1 1.0 0.2 0.2 0.1 group=chunk damage=2",
]
const POSES: Array[String] = [
	"anim 2",
	"anim 1 beacon shift 0 0 0.05",
	"dmg2 0 stack hide",
	"dmg2 0 t1 char 100",
	"dmg2 0 t2 hide",
	"dmg2 0 t3 char 100",
	"dmg2 0 tower turn y 12 -0.4 -0.4 1.0",
]
const EMITTERS: Array[String] = [
	"damage 0.2 0.2 1.0", "dmg_spark -0.2 0.3 1.0", "smoke 0.4 0.4 1.4 group=stack"
]


## The crafted building with `extra_prims` added to the default primitives, and `poses` and
## `emitters` as given (lines of any array).
static func building(
	extra_prims: Array = [], poses: Array = POSES, emitters: Array = EMITTERS
) -> ArtModel:
	var prims: Array = []
	prims.append_array(PRIMS)
	prims.append_array(extra_prims)
	return with_prims(prims, poses, emitters, true)


## A crafted building of exactly these primitive, pose and emitter lines.
static func with_prims(
	prims: Array, poses: Array, emitters: Array, animated: bool = false
) -> ArtModel:
	var model: ArtModel = ArtModel.new()
	model.art_id = &"crafted"
	model.faction = &"fossil"
	model.category = &"bld"
	model.footprint = 2
	model.anim_ms = 100 if animated else 0
	model.anim_kritisk = &"run" if animated else &""
	model.prims = PackedStringArray(prims)
	model.poses = PackedStringArray(poses)
	model.emitters = PackedStringArray(emitters)
	return model


## The number of pixels of `image` in the key band of `faction` (ink, hue and saturation).
static func key_pixels(image: Image, faction: StringName) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a >= MIN_ALPHA and ArtPalette.in_key_band(faction, "#" + pixel.to_html(false)):
				count += 1
	return count


## The picture of damage `stage` (0 intact, 1 or 2) of `model` rasterised at zoom 1 with
## `Image.load_svg_from_string`: the whole body at that stage.
static func stage_image(model: ArtModel, stage: int) -> Image:
	var shots: Dictionary[StringName, ArtGen.Shot] = ArtGen.all_shots(model)
	var polys: Array[ArtRender.Poly] = (
		ArtRender.render(model.primitives(&"hull"), 0.0, model.faction)
		if stage == 0
		else ArtGen.stage_polys(model, stage)
	)
	var layout: ArtGen.Layout = shots[&"hull"].layout
	var image: Image = Image.new()
	image.load_svg_from_string(ArtSvg.frame("t", layout.size, layout.origin, polys), SCALE)
	return image


## The key share of `stage` (1 or 2): its key-band pixels over the intact picture's.
static func key_share(model: ArtModel, stage: int) -> float:
	var intact: int = key_pixels(stage_image(model, 0), model.faction)
	return float(key_pixels(stage_image(model, stage), model.faction)) / maxf(float(intact), 1.0)


## The KRITISK share of a building whose head turns (row 114, ADR 0029 amendment): the team colour
## of the KRITISK picture over the intact picture's, the head counted on both sides,
## `(body at KRITISK + head_dmg2) / (intact hull + head)`. One value per head direction (16), or
## one value for a building without a head, which is `key_share(model, 2)`. The head's team is
## summed beside the body, not composited: the head's cover of the body is ignored.
## - A PNG `sheet` is measured on its published PNGs with `TeamRecolour.coverage`: the hull, its
##   rows from the cut down, the `dmg2` patch (times the exact ratio of its canvas to its raster)
##   and the head frames.
## - A model without a PNG sheet (an SVG sheet, a crafted model) is measured on key-band pixels at
##   `SCALE`, the head frames rasterised from the model's shots.
## A sheet with no `head_dmg2` counts the head unchanged at KRITISK.
static func kritisk_shares(model: ArtModel, sheet: IsoSheetDef = null) -> PackedFloat32Array:
	if sheet != null and sheet.png:
		return _png_shares(sheet)
	return _svg_shares(model)


static func _png_shares(sheet: IsoSheetDef) -> PackedFloat32Array:
	var hull: Image = IsoAtlas.read_png(sheet.path(&"hull", -1))
	var cut: int = sheet.cuts[1]
	var intact: float = TeamRecolour.coverage(hull)
	var body: float = TeamRecolour.coverage(
		hull.get_region(Rect2i(0, cut, hull.get_width(), hull.get_height() - cut))
	)
	var patch: Image = IsoAtlas.read_png(sheet.path(&"dmg2", -1))
	var canvas: Vector2i = sheet.frame_size(&"dmg2")
	body += (
		TeamRecolour.coverage(patch)
		* float(canvas.x * canvas.y)
		/ float(patch.get_width() * patch.get_height())
	)
	var found: PackedFloat32Array = PackedFloat32Array()
	if not sheet.has_part(&"head"):
		found.append(body / intact)
		return found
	for dir: int in DIRS:
		var head: float = TeamRecolour.coverage(IsoAtlas.read_png(sheet.path(&"head", dir)))
		var charred: float = head
		if sheet.has_part(&"head_dmg2"):
			charred = TeamRecolour.coverage(IsoAtlas.read_png(sheet.path(&"head_dmg2", dir)))
		found.append((body + charred) / (intact + head))
	return found


static func _svg_shares(model: ArtModel) -> PackedFloat32Array:
	var intact: float = key_pixels(stage_image(model, 0), model.faction)
	var body: float = key_pixels(stage_image(model, 2), model.faction)
	var found: PackedFloat32Array = PackedFloat32Array()
	var shots: Dictionary[StringName, ArtGen.Shot] = ArtGen.all_shots(model)
	if not shots.has(&"head"):
		found.append(body / maxf(intact, 1.0))
		return found
	var charred: ArtGen.Shot = (
		shots[ArtModel.HEAD_DMG2] if shots.has(ArtModel.HEAD_DMG2) else shots[&"head"]
	)
	for i: int in shots[&"head"].dirs.size():
		var head: float = _shot_key(model, shots[&"head"], i)
		found.append((body + _shot_key(model, charred, i)) / maxf(intact + head, 1.0))
	return found


## The key-band pixels of frame `i` of `shot`, rasterised at `SCALE`.
static func _shot_key(model: ArtModel, shot: ArtGen.Shot, i: int) -> float:
	var polys: Array[ArtRender.Poly] = []
	polys.assign(shot.polys[i])
	var image: Image = Image.new()
	image.load_svg_from_string(
		ArtSvg.frame("t", shot.layout.size, shot.layout.origin, polys), SCALE
	)
	return key_pixels(image, model.faction)


## What is wrong with the KRITISK shares of `model`, one text per direction outside the band (the
## worst direction of a turning head is what counts); empty when it passes. Pass the building's
## `sheet` to measure a pre-rendered one on its published PNGs.
static func share_problems(model: ArtModel, sheet: IsoSheetDef = null) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	# SKADET has no picture of its own (ADR 0034): only stage 2 is read.
	var band: Vector2 = SHARE_BANDS[1]
	var shares: PackedFloat32Array = kritisk_shares(model, sheet)
	for at: int in shares.size():
		if shares[at] < band.x or shares[at] > band.y:
			var where: String = "" if shares.size() == 1 else " d%02d" % at
			found.append(
				"%s stage 2%s: key share %.3f, not in %s" % [model.art_id, where, shares[at], band]
			)
	return found
