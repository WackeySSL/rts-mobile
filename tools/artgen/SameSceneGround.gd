class_name SameSceneGround
extends RefCounted
## The ground of the same-scene check (ADR 0053 section 8, plan row P656e): the terrain kit's
## pieces as the ground layers draw them (`TerrainKit`'s choice, 128 x 64 texels at scale 0.5), and
## the ground bands of `same_scene_ground.tres`. Headless: `Image` only, no renderer.

const BANDS_PATH: String = "res://tools/artgen/same_scene_ground.tres"
const KIT_PATH: String = "res://assets/art/terrain/kit.tres"
const KEY_HUE: float = 300.0  ## The sentinel's hue (ArtPalette's key band is around it).

static var _pieces: Dictionary[String, Image] = {}  ## "path@size" -> the resized piece.


static func load_bands() -> SameSceneGroundBands:
	return load(BANDS_PATH) as SameSceneGroundBands


static func kit() -> TerrainKitDef:
	return load(KIT_PATH) as TerrainKitDef


## The kit piece `key` at `zoom` (64 x 32 px at 1.0), null when the kit has none.
static func piece(k: TerrainKitDef, key: StringName, zoom: float) -> Image:
	if key == &"" or not k.pieces.has(key):
		return null
	var path: String = k.dir.path_join(k.pieces[key])
	var size: Vector2i = Vector2i(
		(Vector2(TerrainKitDef.TILE) * SameScene.ART_SCALE * zoom).round()
	)
	var cache: String = "%s@%s" % [path, size]
	if not _pieces.has(cache):
		var texture: Texture2D = load(path) as Texture2D
		var image: Image = texture.get_image()
		image.convert(Image.FORMAT_RGBA8)
		if image.get_size() != size:
			image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		_pieces[cache] = image
	return _pieces[cache]


## The base piece of `terrain` on cell (`x`, `y`) at `zoom`, null when the kit has no base for it.
static func tile(terrain: StringName, x: int, y: int, zoom: float) -> Image:
	var k: TerrainKitDef = kit()
	return piece(k, TerrainKit.base_key(k, terrain, x, y), zoom)


## The pixel sums the bands judge over `image`'s opaque pixels (`b` is the frozen file).
static func stats(image: Image, b: SameSceneBands) -> Dictionary:
	var out: Dictionary = {&"area": 0, &"sat": 0.0, &"triad": 0, &"key": 0, &"edges": 0}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a < 0.9:
				continue
			out[&"area"] += 1
			out[&"sat"] += c.s
			out[&"triad"] += 1 if _in_triad_band(c, b) else 0
			out[&"key"] += 1 if _in_key_band(c) else 0
			if x + 1 < image.get_width() and y + 1 < image.get_height():
				var right: Color = image.get_pixel(x + 1, y)
				var down: Color = image.get_pixel(x, y + 1)
				if right.a >= 0.9 and down.a >= 0.9:
					var l: float = SameScene._luma(c)
					var d: float = (
						absf(l - SameScene._luma(right)) + absf(l - SameScene._luma(down))
					)
					out[&"edges"] += 1 if d > SameScene.EDGE_STEP else 0
	return out


static func _in_triad_band(c: Color, b: SameSceneBands) -> bool:
	if c.s < b.faction_sat_min:
		return false
	for hue: float in b.faction_hues:
		var gap: float = absf(c.h * 360.0 - hue)
		if minf(gap, 360.0 - gap) <= b.faction_hue_band:
			return true
	return false


static func _in_key_band(c: Color) -> bool:
	var gap: float = absf(c.h * 360.0 - KEY_HUE)
	return c.s >= ArtPalette.BAND_SATURATION and gap <= ArtPalette.BAND_DEGREES


## The scene of `map` at zoom 1.0: each cell's base piece with its edge piece (a blend or a shore)
## over it, as `GroundLayer` draws them, summed. A pair is measured once. The triad share counts
## only the cells of terrains outside `g.triad_skip` (`land` is their area).
static func scene_stats(map: MapDef, b: SameSceneBands, g: SameSceneGroundBands) -> Dictionary:
	var k: TerrainKitDef = kit()
	var ids: Array[StringName] = []
	for def: TerrainDef in map.terrain.terrains:
		ids.append(def.id)
	var symbols: String = ""
	for def: TerrainDef in map.terrain.terrains:
		symbols += def.symbol
	var size: Vector2i = map.size_tiles()
	var at_of: Callable = func(x: int, y: int) -> StringName:
		if x < 0 or y < 0 or x >= size.x or y >= size.y:
			return &""
		return ids[symbols.find(map.rows[y][x])]
	var pairs: Dictionary[String, int] = {}
	for y: int in size.y:
		for x: int in size.x:
			var own: StringName = at_of.call(x, y)
			var edges: Array[StringName] = []
			var diagonals: Array[StringName] = []
			for step: Vector2i in TerrainKit.EDGE_STEPS:
				edges.append(at_of.call(x + step.x, y + step.y))
			for step: Vector2i in TerrainKit.DIAGONAL_STEPS:
				diagonals.append(at_of.call(x + step.x, y + step.y))
			var pair: String = (
				"%s|%s|%s"
				% [
					TerrainKit.base_key(k, own, x, y),
					TerrainKit.edge_key(k, own, edges, diagonals),
					"skip" if g.triad_skip.has(own) else "land"
				]
			)
			pairs[pair] = pairs.get(pair, 0) + 1
	var total: Dictionary = {
		&"area": 0, &"sat": 0.0, &"triad": 0, &"key": 0, &"edges": 0, &"land": 0
	}
	for pair: String in pairs:
		var keys: PackedStringArray = pair.split("|")
		var base: Image = piece(k, StringName(keys[0]), 1.0)
		if base == null:
			continue  # No kit piece: the SVG fallback, outside the kit's bands.
		var cell: Image = base.duplicate() as Image
		var edge: Image = piece(k, StringName(keys[1]), 1.0)
		if edge != null:
			cell.blend_rect(edge, Rect2i(Vector2i.ZERO, edge.get_size()), Vector2i.ZERO)
		var s: Dictionary = stats(cell, b)
		var land: bool = keys[2] == "land"
		s[&"land"] = s[&"area"] if land else 0
		s[&"triad"] = s[&"triad"] if land else 0
		for key: StringName in total:
			total[key] += s[key] * pairs[pair]
	return total


## The ground bands `g` a scene, the kit or a roster sprite on the kit misses, each a line.
static func audit(b: SameSceneBands, g: SameSceneGroundBands) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for path: String in g.maps:
		out.append_array(
			scene_problems(path.get_file().get_basename(), scene_stats(load(path), b, g), g)
		)
	var k: TerrainKitDef = kit()
	for key: StringName in k.pieces:
		var keyed: int = stats(piece(k, key, 2.0), b)[&"key"]
		if keyed > g.key_pixels_max:
			out.append("ground %s key %d above %d" % [key, keyed, g.key_pixels_max])
	for id: String in b.roster:
		var s: SameScene.Sprite = SameScene.sprite(StringName(id), b, 1.0)
		for terrain: String in g.terrains:
			var spread: float = spread_on(s, terrain)
			if spread < b.spread_min:
				out.append("%s on %s spread %.0f below %.0f" % [id, terrain, spread, b.spread_min])
	return out


## The scene bands `m` (from `scene_stats`) misses, each a line naming the scene `label`.
static func scene_problems(
	label: String, m: Dictionary, g: SameSceneGroundBands
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var area: float = maxf(m[&"area"], 1.0)
	var checks: Array = [
		[&"sat", m[&"sat"] / area, g.sat_mean_max],
		[&"triad", float(m[&"triad"]) / maxf(m[&"land"], 1.0), g.triad_share_max],
		[&"density", 100.0 * m[&"edges"] / area, g.density_max],
	]
	for check: Array in checks:
		if check[1] > check[2]:
			out.append("ground %s %s %.3f above %.3f" % [label, check[0], check[1], check[2]])
	return out


## The 32 px greyscale spread of sprite `s` standing on a patch of `terrain` at zoom 1.0: the
## sprite's box with the ground showing round it, as the player sees it.
static func spread_on(s: SameScene.Sprite, terrain: String) -> float:
	var patch: Image = SameScene._patch(terrain, 1.0)
	var at: Vector2i = patch.get_size() / 2 - s.ground
	var shift: Vector2i = -at.min(Vector2i.ZERO)
	var ops: Array = [[patch, shift], [s.shadow, at + shift], [s.body, at + shift]]
	var scene: Image = SameScene._canvas(ops, Color(0, 0, 0, 0))
	var used: Rect2i = s.body.get_used_rect()
	return SameScene._spread(scene.get_region(Rect2i(at + shift + used.position, used.size)))
