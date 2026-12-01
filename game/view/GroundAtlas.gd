class_name GroundAtlas
extends RefCounted
## The ground's one texture (ADR 0023 sections 2 and 5, plan P116): the imported ground tiles
## `ground/<terrain_id>_a|b.svg`, the nine field stages `fields/<kind>_<stage>.svg` and the props,
## the wellhead, the pumpjack's frames and the brine intake, each with its shadow (ADR 0061 section
## 7), packed by `RuntimeAtlas` into one page. The 64 x 32 tiles come first, each a whole diamond,
## and fill the first shelf: a regular grid of 68 x 36 cells (tile and gutter) that a
## `TileSetAtlasSource` reads with a margin of GUTTER_PX and a separation of twice that, drawing
## from the page itself (`use_texture_padding` off: the gutter does that job).

const GROUND_PATH: String = "res://assets/art/svg/ground/%s_%s.svg"
const LOOK_ROOT: String = "res://assets/art/svg/ground_looks"  ## The folders of the looks.
const LOOK_PATH: String = "%s/%s/%s_%s.svg"  ## Root, look, terrain id and variant.
const FIELD_PATH: String = "res://assets/art/svg/fields/%s.svg"
const TILE_PX: Vector2i = Vector2i(64, 32)  ## One cell's diamond; the art is 128 x 64 at 2x.
const KIT_TILE_PX: Vector2i = Vector2i(128, 64)  ## A kit piece: a diamond at 2x, drawn at 0.5.
## The looks of a field cell: oil and gas for FOSSIL cells (`MapDef.field_kinds`), brine for
## LITHIUM cells (ADR 0061 section 7).
const KINDS: Array[StringName] = [&"oil", &"gas", &"brine"]
const BRINE: StringName = &"brine"
const STAGES: Array[StringName] = [&"full", &"half", &"dry"]
const WELLHEAD: StringName = &"wellhead"
const WELLHEAD_SHADOW: StringName = &"wellhead_shadow"
const INTAKE: StringName = &"brine_intake"
const INTAKE_SHADOW: StringName = &"brine_intake_shadow"
## The oil field's pumpjack (P830): `PUMPJACK_FRAMES` frames of one nod, `pumpjack_fNN`, and one
## shadow, on the wellhead's pad and ground point (STYLE.md "Fields").
const PUMPJACK_FRAMES: int = 12
const PUMPJACK_SHADOW: StringName = &"pumpjack_shadow"
const PUMPJACK_ANCHOR: Vector2 = Vector2(26.5, 43.5)  ## (53, 87) at 2x.
## The ground point in each prop's picture, px (STYLE.md "Fields": (56, 88) and (56, 31) at 2x; the
## intake is drawn on the wellhead's canvases).
const ANCHORS: Dictionary[StringName, Vector2] = {
	WELLHEAD: Vector2(28.0, 44.0),
	WELLHEAD_SHADOW: Vector2(28.0, 15.5),
	INTAKE: Vector2(28.0, 44.0),
	INTAKE_SHADOW: Vector2(28.0, 15.5),
	PUMPJACK_SHADOW: Vector2(29.5, 17.0),
	&"pumpjack_f00": PUMPJACK_ANCHOR,
	&"pumpjack_f01": PUMPJACK_ANCHOR,
	&"pumpjack_f02": PUMPJACK_ANCHOR,
	&"pumpjack_f03": PUMPJACK_ANCHOR,
	&"pumpjack_f04": PUMPJACK_ANCHOR,
	&"pumpjack_f05": PUMPJACK_ANCHOR,
	&"pumpjack_f06": PUMPJACK_ANCHOR,
	&"pumpjack_f07": PUMPJACK_ANCHOR,
	&"pumpjack_f08": PUMPJACK_ANCHOR,
	&"pumpjack_f09": PUMPJACK_ANCHOR,
	&"pumpjack_f10": PUMPJACK_ANCHOR,
	&"pumpjack_f11": PUMPJACK_ANCHOR,
}

const KIT_PAGE_WIDTH_PX: int = 4096  ## The kit page is at most this wide and 512 rows high.

var tile_set: TileSet = TileSet.new()  ## One atlas source, id 0, a tile for each ground and stage.
## The kit page (P656d1): the pre-rendered 128 x 64 pieces, a page of its own, one atlas source (id
## 0) in `kit_tile_set`. Empty when no kit piece loaded. Every piece is its 128 x 64 diamond (the
## ground layers stay flat, ADR 0053 A2); a piece of another size is left out.
var kit_tile_set: TileSet = TileSet.new()
var _atlas: RuntimeAtlas = RuntimeAtlas.new()
var _kit_page: RuntimeAtlas = RuntimeAtlas.new()
var _tiles: Dictionary[StringName, Vector2i] = {}  ## Key -> coordinates in the source.
var _kit_tiles: Dictionary[StringName, Vector2i] = {}  ## Piece key -> coordinates in the kit page.
var _kit_terrains: Array[StringName] = []  ## The terrains whose every base variant is on the page.


## The page for the terrain ids `terrain_ids`. An id with no art, or a picture that is not a
## 64 x 32 tile, has no tile (`coords` says (-1, -1)) and its cells stay empty. With a `look` (a
## folder of `ground_looks/`, STYLE.md "Map looks") a terrain that the look has both diamonds for
## uses those in the same keys and the same slots, so the page is no bigger than without one.
static func build(
	terrain_ids: Array[StringName],
	look: StringName = &"",
	root: String = LOOK_ROOT,
	kit: TerrainKitDef = null
) -> GroundAtlas:
	var result: GroundAtlas = GroundAtlas.new()
	var tiles: Dictionary[StringName, Texture2D] = {}
	for id: StringName in terrain_ids:
		for variant: String in ["a", "b"]:
			_add(tiles, StringName("%s_%s" % [id, variant]), path_of(id, variant, look, root))
	for kind: StringName in KINDS:
		for stage: StringName in STAGES:
			var key: StringName = StringName("%s_%s" % [kind, stage])
			_add(tiles, key, FIELD_PATH % key)
	var sources: Dictionary[StringName, Texture2D] = {}
	sources.merge(tiles)
	for prop: StringName in ANCHORS:  # After the tiles: bigger cells, a shelf of their own.
		sources[prop] = load(FIELD_PATH % prop) as Texture2D
	var cell: Vector2i = RuntimeAtlas.cell_size(TILE_PX)
	result._atlas = RuntimeAtlas.build(sources, cell.x * maxi(tiles.size(), 1))
	result._make_tile_set(tiles.keys(), cell)
	if kit != null:
		result._build_kit(kit, terrain_ids)
	return result


func texture() -> ImageTexture:
	return _atlas.texture()


## The CPU page that was uploaded; tests read it, never the texture.
func image() -> Image:
	return _atlas.image()


## The coordinates of the tile `key` in the source, (-1, -1) when it has none.
func coords(key: StringName) -> Vector2i:
	return _tiles.get(key, Vector2i(-1, -1))


## The region of `key` on the page in texels, gutter left out.
func region(key: StringName) -> Rect2i:
	return _atlas.region(key)


## Whether the kit page holds every base variant of `id`, so its cells need no SVG diamond.
func kit_covers(id: StringName) -> bool:
	return _kit_terrains.has(id)


## The coordinates of the kit piece `key` in `kit_tile_set`, (-1, -1) for none.
func kit_coords(key: StringName) -> Vector2i:
	return _kit_tiles.get(key, Vector2i(-1, -1))


## The CPU kit page, for tests; empty when the atlas has no kit.
func kit_image() -> Image:
	return _kit_page.image()


## The region of the kit piece `key` on the kit page in texels, gutter left out.
func kit_region(key: StringName) -> Rect2i:
	return _kit_page.region(key)


## The path of a diamond: the look's when the look has both variants of the terrain, else the
## standard one (a look with only one of the two is no look for that terrain). `root` is the folder
## of the looks, which a test points at a fixture.
static func path_of(
	id: StringName, variant: String, look: StringName, root: String = LOOK_ROOT
) -> String:
	if has_look(id, look, root):
		return LOOK_PATH % [root, look, id, variant]
	return GROUND_PATH % [id, variant]


## Whether the look `look` under `root` has both diamonds of the terrain `id`.
static func has_look(id: StringName, look: StringName, root: String = LOOK_ROOT) -> bool:
	return (
		look != &""
		and ResourceLoader.exists(LOOK_PATH % [root, look, id, "a"])
		and ResourceLoader.exists(LOOK_PATH % [root, look, id, "b"])
	)


static func _add(into: Dictionary[StringName, Texture2D], key: StringName, path: String) -> void:
	var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if texture != null and Vector2i(texture.get_size()) == TILE_PX:
		into[key] = texture


func _make_tile_set(keys: Array, cell: Vector2i) -> void:
	_fill_tile_set(tile_set, _atlas, TILE_PX, keys, cell, _tiles)


## The kit pieces of the terrains in `ids` (base variants, the blends of the terrains that have
## them, the shores, the foam of a cliff's foot, the roads a look's decor lays, a ridge look's cast
## shadows at its rock's foot), as one page of
## 128 x 64 tiles. A piece that does not load or is not 128 wide is left out, and a terrain
## missing a base variant is left to the SVG diamonds.
func _build_kit(kit: TerrainKitDef, ids: Array[StringName]) -> void:
	var images: Dictionary[StringName, Image] = {}
	for id: StringName in ids:
		for kind: StringName in kit.kinds.get(id, PackedStringArray()):
			var listed_kinds: Array[StringName] = [
				TerrainKit.BASE,
				TerrainKit.BLEND,
				TerrainKit.SHORE,
				WallKit.FOAM,
				PropKit.DECK,
				PropKit.PIER,
				TerrainKit.ROAD,
				TerrainKit.EDGE,
				WallKit.SHADOW
			]
			if not listed_kinds.has(kind):
				continue
			for mask: StringName in _masks_of(kit, id, kind):
				var key: StringName = TerrainKitDef.key(id, kind, mask)
				var image: Image = _kit_image(kit.path_of(id, kind, mask))
				if image != null and kit.pieces.has(key):
					images[key] = image
		var listed: PackedInt32Array = kit.variants_of(id, TerrainKit.BASE)
		var whole: bool = not listed.is_empty()
		for variant: int in listed:
			whole = (
				whole
				and images.has(TerrainKitDef.key(id, TerrainKit.BASE, StringName(str(variant))))
			)
		if whole:
			_kit_terrains.append(id)
	if images.is_empty():
		return
	var cell: Vector2i = RuntimeAtlas.cell_size(KIT_TILE_PX)
	_kit_page = RuntimeAtlas.build_images(images, KIT_PAGE_WIDTH_PX)
	_fill_tile_set(kit_tile_set, _kit_page, KIT_TILE_PX, images.keys(), cell, _kit_tiles)


## The masks of `kind` on terrain `id`: a base takes every variant the kit lists for it (its
## `variant_counts`, stones included), a blend or a shore the kind's mask names.
static func _masks_of(kit: TerrainKitDef, id: StringName, kind: StringName) -> PackedStringArray:
	if kind != TerrainKit.BASE:
		return kit.masks.get(kind, PackedStringArray())
	var names: PackedStringArray = PackedStringArray()
	for variant: int in kit.variants_of(id, kind):
		names.append(str(variant))
	return names


## A piece's image, null when it is missing or not exactly 128 x 64 (every ground piece is flat).
static func _kit_image(path: String) -> Image:
	var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if texture == null or Vector2i(texture.get_size()) != KIT_TILE_PX:
		return null
	return texture.get_image()


## `set_def` with one atlas source of `page`, a tile of `size` at each key's region (the page is a
## regular grid of `cell`, a gutter around each tile), the coordinates noted into `into`.
static func _fill_tile_set(
	set_def: TileSet,
	page: RuntimeAtlas,
	size: Vector2i,
	keys: Array,
	cell: Vector2i,
	into: Dictionary[StringName, Vector2i]
) -> void:
	set_def.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	set_def.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	set_def.tile_size = size
	var gutter: Vector2i = Vector2i(RuntimeAtlas.GUTTER_PX, RuntimeAtlas.GUTTER_PX)
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.use_texture_padding = false
	source.texture = page.texture()
	source.texture_region_size = size
	source.margins = gutter
	source.separation = gutter * 2
	for key: StringName in keys:
		var at: Vector2i = (page.region(key).position - gutter) / cell
		into[key] = at
		source.create_tile(at)
	set_def.add_source(source, 0)


## The key of the pumpjack's frame `frame` (0 to PUMPJACK_FRAMES - 1).
static func pumpjack_frame(frame: int) -> StringName:
	return StringName("pumpjack_f%02d" % frame)
