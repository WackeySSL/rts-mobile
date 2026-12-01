extends "res://tools/prerender/bake_model.gd"
## The terrain kit's bake entry (ADR 0053 sections 5 and 7, plan row P656c): renders every part of
## one `assets/art/models/terrain/<id>_detail.tres` as one piece, with the rig of `bake_model.gd`,
## into `<out>/<id>_<part>.png`. A ground piece is its 128 x 64 diamond (more than `BLEED_MAX`
## above it is refused). A wall piece (a part named `wall_*`, amendment A3) is the whole 128 x 136
## canvas whose ground centre, the model's origin, is at (64, 104): the cell's prism, a cell raised
## `RISE_MAX` texels, and at most `RIM_MAX` rows over it. A wall casts no baked shadow.
##   --model res://assets/art/models/terrain/<id>_detail.tres  --out DIR  [--scale 8] [--no-ssao]
## Exit 0 done, 1 a model or a piece failed, 2 usage.

const KitDef: GDScript = preload("res://game/view/TerrainKitDef.gd")
## One ground tile and the wall canvas, texels at 1x (ADR 0053 sections 3 and 7), read from the
## kit's schema so the bake and the kit tests can't drift apart.
const DIAMOND: Vector2i = KitDef.TILE
## The ground canvas's headroom over the diamond: what P656c baked with, kept so that the ground
## pieces stay byte-identical (the rows above the diamond are cut).
const GROUND_HEADROOM: int = 36
## What a ground piece may reach above its diamond, texels: the bleed past the corners (ADR 0053
## section 7). Higher is refused, as is a wall piece that touches the canvas's top row.
const BLEED_MAX: int = 3
## A texel's distance in from the diamond's edge is `(1 - |dx| - |dy|)` times this: the edge's
## length 2 x 32 x 64 over its normal factor, `sqrt(64 ^ 2 + 32 ^ 2)`.
const EDGE_TEXELS: float = 28.6
const SHADOW_CLEAR: float = 4.0  ## The shadow is gone this close to the edge, texels.
const SHADOW_FULL: float = 9.0  ## and whole this far in.
## What reaches less than this (tiles) lies on the ground and casts no baked shadow.
const SHADOW_MIN_TOP: float = 0.02
## The relief kit's cropped canvases (P688, P688c): a `wall_crest_*` piece (a crest's back trim)
## keeps the top `CREST_ROWS` rows of the wall canvas; a `wall_ramp_*` or `wall_corner_*` piece is
## trimmed from the top to one empty row over its art (its height is 32 + the rows over the ground
## centre, so the origin rule (64, height - 32) holds per key and the relief band stays small).
## A ridge look's face, top and fill piece (P656c2b round 3: `wall_face_l<k>_*`,
## `wall_top_<l|c|h|f><n>_*`) is trimmed the same way, so the band holds its low pieces at their
## own height. Every other wall piece is the whole canvas.
const CREST_ROWS: int = KitDef.CREST_ROWS
## A crest piece has `CREST_HEAD` more rows over the top (P688d round 2): its canvas is
## `WALL_CANVAS` taller by that many, origin (64, 104 + CREST_HEAD), cut to the top `CREST_ROWS +
## CREST_HEAD` rows, so the soft cast shadow may rise 8 more texels over the top's apex.
const CREST_HEAD: int = KitDef.CREST_HEAD
## A plateau's back-edge crest (P688d round 2): the lip the model draws, over a drop line and a soft
## cast shadow painted here from the top plane's own geometry, so both are exact functions of the
## distance `d` (tiles, in the grid) beyond the edge. The shadow is black at `CREST_SHADOW_ALPHA`
## just beyond the edge, fading to none at `CREST_SHADOW_REACH` by `(1 - d / reach) ^
## CREST_SHADOW_POW`; the drop line is the ground colour at `CREST_DROP_TONE`, `CREST_DROP` wide,
## the cliff's dark side seen edge on. A band belongs to the cell by SCREEN COLUMN, not by where it
## lies along the edge: the `ne` edge owns the right half of the canvas (x 64 to 127), the `nw`
## edge the left half, so the sheared end of a band never leaves the canvas and neighbouring cells
## join exactly (r1's bands ended along the grid and were cut at the canvas side: a dashed line).
## The `inner_n` piece tapers each half to nothing over `CREST_INNER` of a tile.
const CREST_SHADOW_ALPHA: float = 0.58
const CREST_SHADOW_REACH: float = 0.21
const CREST_SHADOW_POW: float = 1.7
const CREST_DROP: float = 0.03
const CREST_DROP_TONE: float = 0.30
const CREST_INNER: float = 0.3
## A prop (P689a, a part named `prop_*`) is a sorted sprite: the canvas of its art id, texels, with
## the origin at (width / 2, height - PROP_FOOT): the diamond's south vertex is 32 below it and the
## shadow falls past that, so the foot keeps 8 more texels. Its shadow is baked in, with no diamond
## fade; a piece whose art (the shadow too) touches the canvas's edge is refused.
const PROP_FOOT: int = 40
const PROP_CANVAS: Dictionary[StringName, Vector2i] = {
	&"tree": Vector2i(160, 128), &"house": Vector2i(176, 160)
}

static var _ridge_piece: RegEx = RegEx.create_from_string("^wall_(face_l|top_[lchf])\\d")


func _run() -> void:
	_read_args()
	if not (_opts.has("model") and _opts.has("out")):
		printerr("bake_kit: --model and --out are required")
		quit(2)
		return
	var model: DetailModel = DetailModel.read(_opts.model)
	var problems: PackedStringArray = model.problems() if model != null else ["no model"]
	if not problems.is_empty():
		printerr("bake_kit: ", ", ".join(problems))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_opts.out)
	_rig = BakeRig.new()
	root.add_child(_rig)
	_rig.setup(not _opts.has("no-ssao"))
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	var made: int = await _pieces(model)
	_rig.free()
	BakeMaterials.release()
	if _save_failed:
		printerr("bake_kit: %s FAILED, a piece could not be saved" % model.art_id)
		quit(1)
		return
	_write_info()
	print("bake_model: renderer ", stamp())
	print("bake_model: %s, %d frames in %s" % [model.art_id, made, _opts.out])
	quit(0 if made > 0 else 1)


func _pieces(model: DetailModel) -> int:
	var materials: Dictionary = BakeMaterials.for_model(model, Color.WHITE)
	var made: int = 0
	for part: StringName in model.part_names():
		var mesh: BakeMesh = BakeMesh.new(model.art_id)
		model.build(part, mesh)
		var node: Node3D = mesh.to_node(materials)
		if node == null:
			push_error("bake_kit refuses " + mesh.cap_error())
			return 0
		var wall: bool = String(part).begins_with("wall_")
		var prop: bool = String(part).begins_with("prop_")
		if String(part).begins_with("shadow_"):
			node.free()
			made += int(await _shadow_piece(model, part, mesh.triangles))
			continue
		var raw: Image = await _render(
			node, wall, model.art_id if prop else &"", String(part).begins_with("wall_crest_")
		)
		node.free()
		if not _fits(raw, wall or prop):
			push_error("bake_kit: %s_%s rises over its limit" % [model.art_id, part])
			return 0
		var piece: Image = raw
		if prop:
			piece = _under(raw, await _shadow_of(model, part, model.art_id), false)
			if not _inside(piece):
				push_error(
					(
						"bake_kit: %s_%s touches its canvas edge %s of %s"
						% [model.art_id, part, piece.get_used_rect(), piece.get_size()]
					)
				)
				return 0
		elif wall:
			piece = _crop_wall(raw, part)
			if piece == null:
				push_error("bake_kit: %s_%s does not fit its cropped canvas" % [model.art_id, part])
				return 0
			if String(part).begins_with("wall_crest_"):
				piece = _crest_shade(piece, part, model)
		else:
			piece = _cut(_under(raw, await _shadow_of(model, part)))
		var name: String = "%s_%s.png" % [model.art_id, part]
		if not save_piece(piece, String(_opts.out).path_join(name)):
			_save_failed = true
			return 0
		made += 1
		print("bake_kit: %s %d triangles, %s" % [name, mesh.triangles, piece.get_size()])
	return made


## A cast-shadow piece (P656c2b, a part named `shadow_*`): only the shadow of the part's
## casters, which stand outside the cell (a raised neighbour), on the ground diamond, at the
## same-scene shadow alpha, with no fade at the diamond's edge (the band starts at the edge where
## the caster stands). The casters themselves are not drawn. False, and the model failed, when the
## piece is empty or could not be saved.
func _shadow_piece(model: DetailModel, part: StringName, triangles: int) -> bool:
	var raw: Image = await _shadow_of(model, part)
	if raw == null or raw.is_invisible():
		push_error("bake_kit: %s_%s casts no shadow on its cell" % [model.art_id, part])
		_save_failed = true
		return false
	var box: Rect2i = raw.get_used_rect()
	for y: int in range(box.position.y, box.end.y):  # The cell's own diamond only.
		for x: int in range(box.position.x, box.end.x):
			if _inside_diamond(x, y, raw.get_size()) < 0.0:
				raw.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	var clear: Image = Image.create_empty(
		raw.get_width(), raw.get_height(), false, raw.get_format()
	)
	var piece: Image = _cut(_under(clear, raw, false))
	if piece.is_invisible():
		push_error("bake_kit: %s_%s casts no shadow on its cell" % [model.art_id, part])
		_save_failed = true
		return false
	var name: String = "%s_%s.png" % [model.art_id, part]
	if not save_piece(piece, String(_opts.out).path_join(name)):
		_save_failed = true
		return false
	print("bake_kit: %s %d triangles (shadow), %s" % [name, triangles, piece.get_size()])
	return true


## Saves `piece` to `path`; a failed save prints the file and the error and fails the model (no
## `bake_info.json`, exit 1), so the run never exits 0 with a piece missing.
static func save_piece(piece: Image, path: String) -> bool:
	return save_frame(piece, path, "bake_kit")


## The canvas of prop `art_id`: its own entry, else that of the name after a look's prefix (a look's
## own trees, `crags_tree`, P656c2b, take the trees' canvas).
static func prop_canvas(art_id: StringName) -> Vector2i:
	if PROP_CANVAS.has(art_id):
		return PROP_CANVAS[art_id]
	return PROP_CANVAS[StringName(String(art_id).get_slice("_", String(art_id).count("_")))]


## The wall canvas, or the ground one: the diamond at the foot with `GROUND_HEADROOM` rows above it.
## The canvas's point (ax, ay) is the model's origin.
func _render(
	node: Node3D, wall: bool = false, prop: StringName = &"", crest: bool = false
) -> Image:
	_rig.set_node(node)
	if prop != &"":
		var size: Vector2i = prop_canvas(prop)
		return await _rig.render(size.x, size.y, size.x / 2, size.y - PROP_FOOT, _scale())
	if wall:
		var o: Vector2i = KitDef.WALL_ORIGIN
		var head: int = CREST_HEAD if crest else 0
		return await _rig.render(
			KitDef.WALL_CANVAS.x, KitDef.WALL_CANVAS.y + head, o.x, o.y + head, _scale()
		)
	var h: int = GROUND_HEADROOM
	return await _rig.render(DIAMOND.x, DIAMOND.y + h, DIAMOND.x / 2, DIAMOND.y / 2 + h, _scale())


## The part's solids flattened along +gx by `ArtShadow.REACH`, unlit black and opaque, as
## `bake_model.gd`'s shadow frame; null when nothing in it reaches `SHADOW_MIN_TOP`.
func _shadow_of(model: DetailModel, part: StringName, prop: StringName = &"") -> Image:
	var flat: BakeMesh = BakeMesh.new(model.art_id)
	flat.reach = ArtShadow.REACH
	model.build(part, flat, SHADOW_MIN_TOP)
	var black: StandardMaterial3D = StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var materials: Dictionary = {}
	for name: StringName in flat.batches:
		materials[name] = black
	var node: Node3D = flat.to_node(materials, false)
	if node == null:
		return null
	var image: Image = await _render(node, false, prop)
	node.free()
	return image


## The piece over its shadow at the same-scene band's alpha (`bake_info.json`'s), where the
## geometry leaves the ground bare, so a lip's shadow lands on the rock beside it.
func _under(piece: Image, shade: Image, fade: bool = true) -> Image:
	if shade == null or shade.is_invisible():
		return piece
	var alpha: float = _shadow_alpha()
	var box: Rect2i = shade.get_used_rect()
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			if shade.get_pixel(x, y).a > 0.0:
				var keep: float = _edge_fade(x, y, shade.get_size()) if fade else 1.0
				shade.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha * shade.get_pixel(x, y).a * keep))
	shade.blend_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()), Vector2i.ZERO)
	return shade


## How much of the shadow stays at raw texel (`x`, `y`) of the ground canvas: none outside the
## diamond or within `SHADOW_CLEAR` texels (1x) of its edge, full from `SHADOW_FULL` in. A shadow
## that reaches the edge would show over the neighbouring cell as a dashed seam line.
func _edge_fade(x: int, y: int, size: Vector2i) -> float:
	return smoothstep(SHADOW_CLEAR, SHADOW_FULL, _inside_diamond(x, y, size))


## How far raw texel (`x`, `y`) of the ground canvas lies inside the diamond's edge, texels at 1x
## (below 0 outside it).
func _inside_diamond(x: int, y: int, size: Vector2i) -> float:
	var scale: float = _scale()
	var dx: float = absf(float(x) + 0.5 - size.x * 0.5) / (DIAMOND.x * 0.5 * scale)
	var dy: float = (
		absf(float(y) + 0.5 - (size.y - DIAMOND.y * 0.5 * scale)) / (DIAMOND.y * 0.5 * scale)
	)
	return (1.0 - dx - dy) * EDGE_TEXELS


## Whether the render stays in its limit: a wall piece must leave the canvas's top row empty (its
## rim may be taller than `RIM_MAX`, which would be cut), a ground piece may rise `BLEED_MAX` above
## its diamond's top corner.
func _fits(raw: Image, wall: bool) -> bool:
	if raw.is_invisible():
		return true
	var top: int = raw.get_used_rect().position.y
	var limit: int = 1 if wall else (GROUND_HEADROOM - BLEED_MAX) * int(_scale())
	return top >= limit


## Whether the art keeps a texel's margin from every edge of the canvas.
func _inside(piece: Image) -> bool:
	var box: Rect2i = piece.get_used_rect()
	return (
		box.position.x > 0
		and box.position.y > 0
		and box.end.x < piece.get_width()
		and box.end.y < piece.get_height()
	)


## The piece's diamond: the canvas without its headroom rows.
func _cut(raw: Image) -> Image:
	var scale: int = int(_scale())
	return raw.get_region(Rect2i(0, GROUND_HEADROOM * scale, DIAMOND.x * scale, DIAMOND.y * scale))


func _crest_shade(lip: Image, part: StringName, model: DetailModel) -> Image:
	var ground: Color = Color(0.5, 0.5, 0.5)
	for material: DetailMaterial in model.materials:
		if material.id == &"ground":
			ground = material.base
	var drop: Color = Color(
		ground.r * CREST_DROP_TONE, ground.g * CREST_DROP_TONE, ground.b * CREST_DROP_TONE
	)
	var mask: String = String(part).trim_prefix("wall_crest_")
	var east: bool = mask in ["n", "ne", "inner_n"]
	var west: bool = mask in ["n", "nw", "inner_n"]
	var scale: float = _scale()
	var layer: Image = Image.create(lip.get_width(), lip.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in lip.get_height():
		for x: int in lip.get_width():
			var u: float = ((float(x) + 0.5) / scale - 64.0) / 64.0
			var v: float = ((float(y) + 0.5) / scale - float(40 + CREST_HEAD)) / 32.0
			var gx: float = (u + v) * 0.5
			var gy: float = (v - u) * 0.5
			var d: float = 0.0
			var taper: float = 1.0
			if u >= 0.0 and east:
				d = -0.5 - gy
				if mask == "inner_n":
					taper = clampf(1.0 - u / CREST_INNER, 0.0, 1.0)
			elif u < 0.0 and west:
				d = -0.5 - gx
				if mask == "inner_n":
					taper = clampf(1.0 + u / CREST_INNER, 0.0, 1.0)
			if d <= 0.0 or d >= CREST_SHADOW_REACH or taper <= 0.0:
				continue
			var shade: float = (
				CREST_SHADOW_ALPHA * pow(1.0 - d / CREST_SHADOW_REACH, CREST_SHADOW_POW) * taper
			)
			var edge: float = taper if d < CREST_DROP else 0.0
			var alpha: float = edge + shade * (1.0 - edge)
			layer.set_pixel(
				x, y, Color(drop.r, drop.g, drop.b, alpha) if edge > 0.0 else Color(0, 0, 0, alpha)
			)
	layer.blend_rect(lip, Rect2i(Vector2i.ZERO, lip.get_size()), Vector2i.ZERO)
	return layer


## The wall canvas `raw` cut to its part's rows (see `CREST_ROWS`), null when the art lies outside.
@warning_ignore("integer_division")
func _crop_wall(raw: Image, part: StringName) -> Image:
	var scale: int = int(_scale())
	var width: int = KitDef.WALL_CANVAS.x * scale
	var rows: int = KitDef.WALL_CANVAS.y * scale
	var box: Rect2i = raw.get_used_rect()
	if String(part).begins_with("wall_crest_"):
		var cut_rows: int = (CREST_ROWS + CREST_HEAD) * scale
		return raw.get_region(Rect2i(0, 0, width, cut_rows)) if box.end.y <= cut_rows else null
	if (
		String(part).begins_with("wall_ramp_")
		or String(part).begins_with("wall_corner_")
		or _ridge_piece.search(String(part)) != null
	):
		var cut: int = maxi(box.position.y / scale - 1, 0) * scale
		return raw.get_region(Rect2i(0, cut, width, rows - cut))
	return raw
