class_name FxPage
extends RefCounted
## The effects page (ADR 0059 section 3, plan row P763): the pictures the life and effects layers
## draw, packed once per app run into ONE RGBA8 texture (`RuntimeAtlas`), so AirFx (and the rings
## it draws), EffectsLayer and ProjectileLayer each paint a batch from one texture and the draw
## calls stay where PerfBases pins them. It holds every frame of every `LifeRegions` kind of the
## life atlas, the four regions of the effects atlas (`EffectsLayer` BURST, PUFF, FLASH;
## `ProjectileLayer` SHELL, which stays until P886), the 16 heading frames of each missile kind
## (P882, `proj/<kind>/<NN>`), and each `FxRegions` flipbook strip on disk, one cell per strip, and
## one generated region, the UV cell (`FxUvCell`, key `effects/uv`) that the shader's coded quads
## (P771) read their region-local UV from. The pictures are the imported textures' pixels (px of
## the imported texture, SVG scale 0.5), so a region here is the same look at new coordinates. The
## projectile frames are rasterised from their SVG. `strike_atlas.svg` stays StrikeFx's own
## texture, the crater sheet DecalLayer's.
## A strip that is missing, unreadable or does not fit `MAX_SIZE` is left out and named
## (`left_out`), never fatal. The CPU image is kept only when a test asks (`keep_image`): in the
## game the upload is the only copy. View only.

const MAX_SIZE: Vector2i = Vector2i(2048, 1024)
const EFFECTS_ART: String = "res://assets/art/svg/fx/effects_atlas.svg"
## The one size a strip may have: `FxRegions.FRAMES` cells of `FxRegions.CELL` in a row.
const STRIP_SIZE: Vector2i = Vector2i(FxRegions.CELL * FxRegions.FRAMES, FxRegions.CELL)
## The projectile bodies on the page (P881,
## `assets/art/iso/<faction>/proj/proj_<kind>_hull_d<NN>.svg`): each kind's faction folder,
## and the frames per kind (the vehicles' 16 headings, as `UnitLayer`).
## The one list of what is rasterised: the two missiles and the bomb (P887, `BombFall`; both
## factions' bombers drop it). The shell bodies (`tank_shell`, `artillery_shell`, `aa_shell`) join
## it in P886; until then the shells are the SHELL quad of the effects atlas.
const PROJ_FACTION: Dictionary[StringName, StringName] = {
	&"breaker_missile": &"renew",
	&"wildcatter_rocket": &"fossil",
	&"bomb": &"fossil",
}
const PROJ_FRAMES: int = 16
## Texels per px of the 2x art, the units' bake scale (`WorldSort.bake_scale` 1.0): a frame is drawn
## at half its canvas in world px, so a 2x phone at zoom 1 shows one texel per screen px, crisp.
const PROJ_BAKE_SCALE: float = 1.0

static var _shared: FxPage = null

var _atlas: RuntimeAtlas = RuntimeAtlas.new()
var _left_out: Array[StringName] = []


## The page of this app run: built on the first call from the files, then the same object.
static func shared() -> FxPage:
	if _shared == null:
		_shared = build(load_strips())
		for kind: StringName in _shared._left_out:  # Reported here, so `build` stays quiet for tests.
			push_warning("FxPage: strip %s left out (missing, wrong size or past MAX_SIZE)" % kind)
	return _shared


## The key of frame `frame` of the life kind `kind`.
static func life_key(kind: StringName, frame: int = 0) -> StringName:
	return StringName("life/%s/%d" % [kind, frame])


## The key of effects region `name` (`burst`, `puff`, `flash`, `shell` or `uv`).
static func effects_key(name: StringName) -> StringName:
	return StringName("effects/%s" % name)


## The key of heading frame `frame` (0 to 15) of projectile kind `kind`, `proj/<kind>/<NN>`.
static func proj_key(kind: StringName, frame: int) -> StringName:
	return StringName("proj/%s/%02d" % [kind, frame])


## The SVG of heading frame `frame` of projectile kind `kind`.
static func proj_path(kind: StringName, frame: int) -> String:
	return "res://assets/art/iso/%s/proj/proj_%s_hull_d%02d.svg" % [PROJ_FACTION[kind], kind, frame]


static func strip_key(kind: StringName) -> StringName:
	return StringName("strip/%s" % kind)


## The strips of `FxRegions` that exist, kind -> image (null for one that is missing or unreadable;
## `build` reports and leaves it out).
static func load_strips() -> Dictionary[StringName, Image]:
	var strips: Dictionary[StringName, Image] = {}
	for kind: StringName in FxRegions.ANCHORS:
		var path: String = FxRegions.path(kind)
		var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		strips[kind] = texture.get_image() if texture != null else null
	return strips


## A page of the life and effects pictures and `strips` (kind -> the whole strip image). A strip
## that is null, not `STRIP_SIZE` or would take the page past `MAX_SIZE` (either way) is left out
## and listed in `left_out`.
static func build(strips: Dictionary[StringName, Image], keep_image: bool = false) -> FxPage:
	var page: FxPage = FxPage.new()
	var sources: Dictionary[StringName, Image] = {}
	var life: Texture2D = load(LifeRegions.LIFE_ART) as Texture2D
	_add_life(sources, life.get_image() if life != null else null)
	var effects: Texture2D = load(EFFECTS_ART) as Texture2D
	_add_effects(sources, effects.get_image() if effects != null else null)
	_add_projectiles(sources)
	sources[effects_key(&"uv")] = FxUvCell.image()
	sources[effects_key(&"shadow")] = FxShadowCell.image()  # P885b: the projectiles' ground shadow.
	for kind: StringName in strips:
		var image: Image = strips[kind]
		if image == null or image.get_size() != STRIP_SIZE:
			page._leave_out(kind)  # Missing, empty or not FRAMES cells of CELL (`frame_region`).
			continue
		sources[strip_key(kind)] = image
		var at: Vector2i = _size_of(sources)
		if at.x > MAX_SIZE.x or at.y > MAX_SIZE.y:
			sources.erase(strip_key(kind))
			page._leave_out(kind)
	page._atlas = RuntimeAtlas.build_images(sources, MAX_SIZE.x, keep_image)
	return page


## The one texture every host paints from.
func texture() -> ImageTexture:
	return _atlas.texture()


## The page size, as built.
func size() -> Vector2i:
	var made: ImageTexture = _atlas.texture()
	return Vector2i(made.get_size()) if made != null else Vector2i.ZERO


## The CPU image (gutters included); empty unless the page was built with `keep_image`.
func image() -> Image:
	return _atlas.image()


## The kinds of strip that did not make it onto the page.
func left_out() -> Array[StringName]:
	return _left_out


func has_region(key: StringName) -> bool:
	return _atlas.has_region(key)


## The region of `key` in page texels; empty for a key that is not on the page.
func region(key: StringName) -> Rect2:
	return Rect2(_atlas.region(key))


## The regions of the effects `names` on the page, in their order (a host's table).
func effects_regions(names: Array[StringName]) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for name: StringName in names:
		found.append(region(effects_key(name)))
	return found


## Heading frame `frame` of projectile kind `kind`, in page texels (empty for a frame that failed
## to load).
func proj_region(kind: StringName, frame: int) -> Rect2:
	return region(proj_key(kind, frame))


## The UV cell (`FxUvCell`) inset by half a texel, in page texels: what a coded quad draws.
func uv_region() -> Rect2:
	return FxUvCell.inset(region(effects_key(&"uv")))


## Frame `frame` of life kind `kind`, in page texels (`LifeRegions.region`, moved to the page).
func life_region(kind: StringName, frame: int = 0) -> Rect2:
	return region(life_key(kind, frame))


## Cell `frame` of flipbook `kind`: the strip's region moved by `FxRegions.region(frame)`.
func frame_region(kind: StringName, frame: int) -> Rect2:
	var strip: Rect2 = region(strip_key(kind))
	if strip.size == Vector2.ZERO:
		return Rect2()
	var cell: Rect2 = Rect2(FxRegions.region(frame))
	return Rect2(strip.position + cell.position, cell.size)


static func _add_life(sources: Dictionary[StringName, Image], image: Image) -> void:
	if image == null or image.is_empty():
		push_warning("FxPage: the life atlas has no image to read")
		return
	for kind: StringName in LifeRegions.ATLAS:
		if LifeRegions.ATLAS[kind] != LifeRegions.Atlas.LIFE:
			continue
		for frame: int in LifeRegions.FRAMES[kind]:
			sources[life_key(kind, frame)] = image.get_region(LifeRegions.region(kind, frame))


static func _add_effects(sources: Dictionary[StringName, Image], image: Image) -> void:
	if image == null or image.is_empty():
		push_warning("FxPage: the effects atlas has no image to read")
		return
	var regions: Dictionary[StringName, Rect2] = {
		ProjectileLayer.PAGE_SHELL: ProjectileLayer.SHELL_REGION,
	}
	for index: int in EffectsLayer.REGIONS.size():  # Named once, in EffectsLayer.PAGE_KEYS.
		regions[EffectsLayer.PAGE_KEYS[index]] = EffectsLayer.REGIONS[index]
	for name: StringName in regions:
		sources[effects_key(name)] = image.get_region(Rect2i(regions[name]))


## Every heading frame of every projectile kind, rasterised from its SVG at `PROJ_BAKE_SCALE`. A
## frame that does not load is left out with a warning (its quad is not drawn).
static func _add_projectiles(sources: Dictionary[StringName, Image]) -> void:
	for kind: StringName in PROJ_FACTION:
		for frame: int in PROJ_FRAMES:
			var path: String = proj_path(kind, frame)
			var image: Image = Image.new()
			var text: String = FileAccess.get_file_as_string(path)
			if image.load_svg_from_string(text, PROJ_BAKE_SCALE) != OK or image.is_empty():
				push_warning("FxPage: projectile frame %s did not load" % path)
				continue
			sources[proj_key(kind, frame)] = image


## The size the page of `sources` would have at `MAX_SIZE.x` wide (the layout is pure).
static func _size_of(sources: Dictionary[StringName, Image]) -> Vector2i:
	var cells: Array[Vector2i] = []
	for key: StringName in sources:
		cells.append(RuntimeAtlas.cell_size(sources[key].get_size()))
	var places: Array[Vector2i] = []
	return RuntimeAtlas.layout(cells, MAX_SIZE.x, places)


func _leave_out(kind: StringName) -> void:
	_left_out.append(kind)
