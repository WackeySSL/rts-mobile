class_name ArtIcon
extends RefCounted
## The item card of a type (ADR 0023 section 5, the canvas's "Byggekort"): its default view
## (`d06`, `d10` for the Lumen Accord, the one view of a building) and its cast shadow on a dark
## plate with a faint 2:1 grid and a corner in the faction's fixed colour, 128 x 128 px. It is a
## texture import like every UI icon, no player's atlas bakes it, so the sentinel key of a team
## zone is drawn in the faction's own fixed colour (ADR 0050 section 3).

const SIZE: int = 128
const PLATE: String = "#1C2127"
const RIM: String = "#2F363D"
const GRID: String = "#2A3036"
const GRID_STEP_PX: int = 16  ## Between two lines of one family: a grid diamond is 32 x 16 px.
const GRID_LINE_PX: float = 1.5
const INSET_PX: float = 6.0  ## The grid and the picture keep this far from the card's edge.
const FIT_PX: Vector2 = Vector2(104.0, 92.0)  ## The room for the picture and its shadow.
const MAX_SCALE: float = 1.5  ## A small unit is enlarged, not past this.
const CORNER_PX: int = 36  ## The faction-colour corner, top left.


## The SVG text of the card of `model`.
static func card(model: ArtModel) -> String:
	var dir: int = model.default_dir()
	var yaw: float = 0.0 if model.category == &"bld" else ArtGen.yaw(dir)
	# The moving element of a building stands at rest in the card, sorted with the hull.
	var at_rest: Array[ArtPrim] = model.primitives(&"hull") + model.primitives(ArtPrim.ANIM)
	# A rotor's blades stand still in the card, sorted with the hull; its blur disc is left out.
	for prim: ArtPrim in model.primitives(ArtPrim.ROTOR):
		if prim.shape != &"disc":
			at_rest.append(prim)
	var body: Array[ArtRender.Poly] = ArtDetail.render(model, at_rest, yaw)
	for part: StringName in [&"turret", &"head"]:
		var parts: Array[ArtRender.Poly] = ArtDetail.render(
			model, model.primitives(part), ArtGen.yaw(dir)
		)
		var at: Vector2 = ArtGen.mount_px(model, 6 if model.category == &"bld" else dir)
		for poly: ArtRender.Poly in parts:
			for i: int in poly.points.size():
				poly.points[i] += at
		body.append_array(parts)
	for poly: ArtRender.Poly in body:
		poly.fill = _dressed(poly.fill, model.faction)
		poly.stroke = _dressed(poly.stroke, model.faction)
	var ids: Dictionary[String, String] = ArtDetail.sheen_ids(body)
	var shadow: Array[ArtRender.Poly] = ArtShadow.polys(model.shadow_prims(), yaw)
	var box: Rect2 = ArtRender.bounds(shadow + body)
	var scale: float = minf(minf(FIT_PX.x / box.size.x, FIT_PX.y / box.size.y), MAX_SCALE)
	var origin: Vector2 = Vector2.ONE * SIZE / 2.0 - box.get_center() * scale
	var lines: PackedStringArray = _ground(model.faction)
	var defs: PackedStringArray = ArtDetail.defs(ids)
	lines.append_array(ArtSvg.group('opacity="%s"' % ArtShadow.OPACITY, shadow, origin, scale))
	lines.append_array(
		ArtSvg.group(
			'stroke-width="%d" stroke-linejoin="round"' % ArtSvg.EDGE_PX, body, origin, scale, ids
		)
	)
	var comment: String = (
		"%s item card: %s from assets/art/models, do not edit" % [model.art_id, ArtGen.MARKER]
	)
	return ArtSvg.document(comment, Vector2i(SIZE, SIZE), defs + lines)


## The SVG text of the card's ground with no picture: the plate, the grid and the faction corner.
## A pre-rendered building's card (`tools/prerender/BakeCard.gd`, ADR 0053 section 5) draws its
## picture on this, so the two kinds of card share one look and one writer of it.
static func plate(faction: StringName) -> String:
	var comment: String = "%s card plate: %s, do not edit" % [faction, ArtGen.MARKER]
	return ArtSvg.document(comment, Vector2i(SIZE, SIZE), _ground(faction))


static func _ground(faction: StringName) -> PackedStringArray:
	var lines: PackedStringArray = ArtSvg.group('stroke-width="2"', [_plate()])
	lines.append_array(ArtSvg.group("", _grid()))
	lines.append_array(ArtSvg.group("", [_corner(faction)]))
	return lines


## The plate, a square with its corners cut.
static func _plate() -> ArtRender.Poly:
	var plate: ArtRender.Poly = ArtRender.Poly.new()
	plate.points = _points(
		[[8, 2], [120, 2], [126, 8], [126, 120], [120, 126], [8, 126], [2, 120], [2, 8]]
	)
	plate.fill = PLATE
	plate.stroke = RIM
	return plate


## `hex` with a sentinel key colour swapped for the faction's fixed colour of the same tone; a
## sheen fill (`sheen:<top>:<bottom>`) is dressed stop by stop.
static func _dressed(hex: String, faction: StringName) -> String:
	if hex.begins_with(ArtDetail.SHEEN):
		var stops: PackedStringArray = hex.trim_prefix(ArtDetail.SHEEN).split(":")
		for i: int in stops.size():
			stops[i] = _dressed(stops[i], faction)
		return ArtDetail.SHEEN + ":".join(stops)
	var at: int = ArtPalette.SENTINEL.find(hex)
	return hex if at < 0 else ArtPalette.tone(faction, ArtPalette.FACTION, at)


## The corner in the faction's fixed colour, over the grid.
static func _corner(faction: StringName) -> ArtRender.Poly:
	var corner: ArtRender.Poly = ArtRender.Poly.new()
	corner.points = _points([[8, 2], [CORNER_PX, 2], [2, CORNER_PX], [2, 8]])
	corner.fill = ArtPalette.tone(faction, ArtPalette.FACTION, ArtPalette.LEFT)
	return corner


## Lines of slope 1/2 and -1/2 through the card's centre every `GRID_STEP_PX`, each a thin strip.
static func _grid() -> Array[ArtRender.Poly]:
	var found: Array[ArtRender.Poly] = []
	var high: float = SIZE - INSET_PX
	for slope: float in [0.5, -0.5]:
		for k: int in range(-8, 16):
			var c: float = k * GRID_STEP_PX
			# The line y = slope x + c inside the inset square.
			var x0: float = maxf(INSET_PX, minf((INSET_PX - c) / slope, (high - c) / slope))
			var x1: float = minf(high, maxf((INSET_PX - c) / slope, (high - c) / slope))
			if x1 - x0 < 1.0:
				continue
			var strip: ArtRender.Poly = ArtRender.Poly.new()
			var y0: float = slope * x0 + c
			var y1: float = slope * x1 + c
			strip.points = PackedVector2Array(
				[
					Vector2(x0, y0),
					Vector2(x1, y1),
					Vector2(x1, y1 + GRID_LINE_PX),
					Vector2(x0, y0 + GRID_LINE_PX)
				]
			)
			strip.fill = GRID
			found.append(strip)
	return found


static func _points(pairs: Array) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for pair: Array in pairs:
		points.append(Vector2(pair[0], pair[1]))
	return points
