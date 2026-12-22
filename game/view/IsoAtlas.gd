class_name IsoAtlas
extends RefCounted
## The per-match atlas of the sorted world (ADR 0023 sections 2 and 5, plan P113): the frames of
## every player's faction, recoloured to the player's triad (`IsoPlayerArt.recolour`), rasterised
## with `Image.load_svg_from_string` and packed by `RuntimeAtlas` into pages (`texture(page)`): the
## y-sorted world is page `PAGE_SORTED`, one texture, so every sorted sprite batches into one call.
## `build` is for the main thread at match start.
## Each page is 4096 px wide and at most 4096 tall, cells packed tallest raster first (canvas height
## times `part_factor`). The bake scale is the largest `bake_scale * SCALE_STEP ^ k` (k = 0, 1,
## 2, ...), not below MIN_SCALE, whose page fits; the engine rounds a raster per axis, so a
## sprite draws its region at `0.5 / texels` per axis, `texels = raster_size / canvas` (see
## `texels_per_px`). When none fits, or there is no frame, the atlas is empty and the caller
## decides.
## A frame no key colour touches (a shadow) is baked once and shared by the players of a faction.
## A sheet of faction `neutral` is collected for every player, so each of its frames is one slot.
## The CPU page is dropped after the upload unless `keep_image` is set (tests read it).
## Two pages (P237, ADR 0036 section 15): the y-sorted world's frames lie on `PAGE_SORTED`; the cast
## shadows (part `shadow`, units' and buildings') are drawn in unsorted layers (the decal layer at
## z 1, the rigs' shadow children at z 2) and lie on `PAGE_UNSORTED`, which frees about 900 rows of
## the sorted page and later takes the flyers. A region lies in the texels of ITS page: take the
## texture with `texture_at(base)` (what `WorldSort.show_base` does) or `texture_for(part)`, never
## `texture()` for a part that may be on the other page. `page_of(part, flies)` is keyed by the part
## and by whether its sheet is an aircraft's (`IsoSheetDef.flies`, P243): every part of a flyer's
## sheet is on the unsorted page, because `AirLayer` is not in the y-sort. Region keys do not
## change, and one scale fits both pages (the lower of the two `fit_scale` answers).
## The trim (ADR 0036 section 15, P305 and P306): a directional frame (`IsoSheetDef.has_boxes`) is
## cropped to its tight box before it is packed, so a cell holds the drawn pixels and not the
## canvas's empty margin; the crop is `trim_rect`, cut out of the untrimmed raster. The table keeps
## each frame's sprite offset (`frame_offset`: the crop's top-left minus the part's origin, in
## texels), which `WorldSort.show_base` writes with the region, so the picture does not move. A
## frame without a box (a building's body, patches, `anim`, shadows, the neutral sheet) is its whole
## raster and its offset is `-origin * texels`, what `WorldSort.dress` writes. `texels_per_px` keeps
## the untrimmed canvas.
## The frame axis (ADR 0027 section 4): a part may have several frames per direction
## (`IsoSheetDef.frame_count`), each its own file and slot. The regions of all frames lie in one
## packed table, a group of `frame_count` entries per (player, art id, part, direction), frame 0
## first. `base` finds a group's first index with one key built from strings, which a caller asks
## when a sprite is dressed or turns; a frame change after it is `frame_region(base, frame)`, a
## table read that builds no string (`keys_built` is the test hook that proves it), and
## `frame_count_at(base)` is the group's own length, for a caller that wraps its frames.
## Pre-rendered frames (ADR 0053 sections 4 and 5, plan P644a2): a sheet with `png` has `.png`
## frames (the `keep` importer), decoded with `load_png_from_buffer`. Its keyed parts
## (`IsoSheetDef.keyed`) are one slot per player, the others one per faction, as an SVG frame
## that a key colour touches or not; so the page, the regions and the offsets are an SVG sheet's
## of the same canvases. Each player's keyed frames go as one strip through `recolour` (strip,
## player -> image: `WorldSort`'s `TeamRecolourPass`); without it, and under the dummy renderer,
## they stay in the sentinel. Below bake scale 1.0 a frame is resized with Lanczos on premultiplied
## alpha after the recolour; at 1.0 it must already be its raster and nothing is resized.
## Mission-only sheets (`IsoSheetDef.mission_only`, P728's captives, ADR 0056 section 18): `build`
## and `planned_page` leave them out unless `include` names their art id, so a skirmish's and the
## tutorial's pages never carry them. The mission rows fill `include` from the mission scenario; a
## mission map with relief must fit its included sheets and its band in `PAGE_BUDGET_PX`, or take
## a smaller band. A build whose sorted page passes the budget, or whose scale had to drop, says so
## (`over_budget`) and still bakes every frame: nothing is clipped.
## Sorted shadows (P687d, ADR 0055): a build with a band (a relief map) also bakes a copy of each
## ground rig's shadow on `PAGE_SORTED`, part `SORTED_SHADOW`, at `SORTED_SHADOW_FACTOR` and in
## `SORTED_SHADOW_DIRECTIONS` directions (every second one of a vehicle's 16, all 8 of a squad's),
## trimmed to its drawn box like a sorted frame. A lifted rig draws its shadow inside the y-sort, so
## it takes this copy and keeps the sorted batch; a low rig keeps the unsorted shadow. A flat map
## bakes none, so its pages do not change. Buildings and flyers have no copy.

const PAGE_MAX_PX: int = 4096
const PAGE_BUDGET_PX: int = 3584  ## 7/8 of the page: the sorted page's budget (ADR 0027 section 4).
const SCALE_STEP: float = 0.875  ## A step of 7/8 keeps scale times a canvas exact in a float.
const MIN_SCALE: float = 0.25
const WALL_MEAN: float = 0.5  ## The mean grey of a wall piece: the divisor of the dim tint (P215).
## The hand-written neutral sheet of the damage overlays (ADR 0028 section 4), read from this one
## path and not through the index; the file may not exist yet (row P160), and then there is none.
const NEUTRAL_SHEET: String = "res://assets/art/svg/damage/damage_sheet.tres"
const NEUTRAL: StringName = &"neutral"  ## The faction of a sheet every player's atlas carries.
## The neutral sheet of the selection mark's ticks (UF2, `RingSize`), read like `NEUTRAL_SHEET`.
const MARK_SHEET: String = "res://assets/art/svg/ui/select/select_sheet.tres"
## The pages: the y-sorted world's, and the unsorted layers' (ADR 0036 section 15's page rule).
const PAGE_SORTED: int = 0
const PAGE_UNSORTED: int = 1
const PAGES: int = 2
## The parts of `PAGE_UNSORTED`: only parts drawn outside the y-sort.
const UNSORTED_PARTS: Array[StringName] = [&"shadow"]
const SHADOW: StringName = &"shadow"
## The sorted copy of a ground rig's shadow (P687d): its frames lie on `PAGE_SORTED`; its art is the
## sheet's `SHADOW` part (`art_part`). A view constant, not balance, as `DAMAGE_SCALE` is.
const SORTED_SHADOW: StringName = &"shadow_sorted"
const SORTED_SHADOW_FACTOR: float = 0.375
const SORTED_SHADOW_DIRECTIONS: int = 8
## The lifted buildings' shadows (P687e): one soft blob per footprint on `PAGE_SORTED`, art id
## `BLOB_ART`, part `SORTED_SHADOW`, direction the footprint (1, 2 or 3). Each blob is the mean of
## the shadows of the build's buildings of that footprint, aligned at their origins, so it has
## their size, place and darkness but no one building's shape (`ShadowBlob`).
const BLOB_ART: StringName = &"_shadow_blob"

## The damage patches (`dmg1`, `dmg2`, ADR 0028 section 3, amended 2026-11-03) are rasterised at
## `bake_scale * DAMAGE_SCALE` so that their large frames keep the page in its budget; every other
## part stays at `bake_scale`. A view constant, not balance. `part_factor` is the one place that
## names the parts; `WorldSort.dress` sizes a sprite per axis from the raster, so it is right for
## a patch too. The generator's 4 px art overlap at the cut is 3 texels at bake scale 1.0 and
## under one at MIN_SCALE, so the rule for the Damage child (P159) keeps the body clipped and the
## overlap > 0 at every scale (the drawn position at MIN_SCALE is P159's test). It assumes even
## canvases, as all 80 real parts are: an odd one at 0.25 gives exactly 0 (H=101, cut=97).
## Every row below holds for a patch that is a sibling of the body (same parent, same position);
## under the ghost body (`BuildingAnims.dress_ghost`) the patch is a child with `scale =
## body_texels / patch_texels` and `offset = -origin * patch_texels`, as the ghost's Anim.
## `show_frame` and `show_base` rewrite `region_rect`, so apply the trim again after each one.
## (a) trim the body at T = `body_cut_row(cut, canvas_h, region_h)` texels: `region.position.y +=
## T`, `region.size.y -= T`, `offset.y += T`; (b) set `region_filter_clip_enabled = true` on the
## trimmed body; (c) the patch uses its whole region, through `dress`; (d) invariant, strict:
## `(patch.offset.y + patch region.size.y) * patch.scale.y > body.offset.y * body.scale.y`.
const DAMAGE_SCALE: float = 0.75
const DAMAGE_PARTS: Array[StringName] = [&"dmg1", &"dmg2"]

## The wall band (ADR 0053 A5, plan P656d2): the raised walls' pieces, lit and dim, packed on
## shelves of their own under every sheet's frames of `PAGE_SORTED`, after them, so no frame's
## region moves, and drawn with no material. It is the relief band of ADR 0055 section 9 (plan
## P686) once the relief pieces join it: at most `WALL_BAND_ROWS_MAX` rows, packed tallest piece
## first (`wall_band`) by `RuntimeAtlas.band_layout`, which stacks short pieces under taller ones.
const WALL_BAND_ROWS_MAX: int = 640
const WALL_LIT: String = "lit:"

static var _keys_built: int = 0
static var _shadow_boxes: Dictionary[String, Rect2i] = {}  ## `shadow_box` per frame file.
## The blobs made so far (P687e), by the shadow files they are made of: a blob is a function of
## those files alone, so a page plan or a second bake reuses it. Never written after it is made.
static var _blobs: Dictionary[String, Image] = {}
static var _blob_origins: Dictionary[String, Vector2i] = {}  ## Each blob's origin (`_blobs`).

## Footprint -> the canvas (2x art px) of its blob (P687e), set at the bake; empty without blobs.
## What a sprite showing a blob is sized by (`BuildingLayer._dress_blob`). Read it, never write it.
var blob_canvases: Dictionary[int, Vector2i] = {}
var masks: BuildingMasks = BuildingMasks.new()  ## The buildings' pictures, for a tap (row 269).
var _pages: Array[RuntimeAtlas] = []  ## By page; filled in `_init`.
var _page_textures: Array[ImageTexture] = []  ## By page, set at the bake: one lookup per frame.
var _table_page: PackedByteArray = PackedByteArray()  ## Parallel to `_table`: the entry's page.
var _index: Dictionary[StringName, int] = {}  ## Frame group key -> its base in `_table`.
var _table: Array[Rect2i] = []  ## One region per baked frame, a group's frames side by side.
## Parallel to `_table`: the sprite offset of the frame's region, texels (`frame_offset`).
var _offsets: PackedVector2Array = PackedVector2Array()
var _spans: PackedInt32Array = PackedInt32Array()  ## Parallel to `_table`: frames at a base.
var _scale: float = 0.0
var _bake_usec: int = 0
var _band_rows: int = 0
var _over_budget: bool = false


func _init() -> void:
	for page: int in PAGES:
		_pages.append(RuntimeAtlas.new())
		_page_textures.append(null)


## Every sheet of `res://assets/art/iso/index.tres`, as P99b wrote them; empty, with an error,
## when the index is not there.
static func load_sheets() -> Array[IsoSheetDef]:
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	if index == null:
		push_error("IsoAtlas: no sheet index at %s" % IsoIndex.PATH)
		return []
	return index.sheets.duplicate()


## The neutral sheet at `path`, null while the file does not exist: no error, no slot, a bake as
## it was before the sheet. A file there that is no neutral `IsoSheetDef` is an error, and null.
static func load_neutral_sheet(path: String) -> IsoSheetDef:
	if not ResourceLoader.exists(path):
		return null
	var sheet: IsoSheetDef = load(path) as IsoSheetDef
	var problem: String = neutral_problem(sheet, path)
	if problem != "":
		push_error(problem)
		return null
	return sheet


## What is wrong with `sheet` read from `path` as the neutral sheet, "" when nothing is.
static func neutral_problem(sheet: IsoSheetDef, path: String) -> String:
	if sheet == null or sheet.faction != NEUTRAL:
		return "IsoAtlas: %s is no neutral IsoSheetDef" % path
	for views: int in sheet.counts:
		if views != 1:
			return "IsoAtlas: %s has a neutral part with %d views, not 1" % [path, views]
	return ""


## The atlas of `players` (index = player slot, see `region`) over `sheets`, requesting
## `bake_scale`. `reader` (path -> SVG text) replaces the file read; tests craft frames with it.
## `_wall_shade` (the fog's explored alpha) no longer shapes the band (P742): the band holds lit
## pieces only, and the dim state is `state_colour(true, shade)` at draw time. The parameter
## stays so that callers are unchanged.
## `include` names the mission-only sheets this build carries (empty: none, see the class comment).
static func build(
	sheets: Array[IsoSheetDef],
	players: Array[IsoPlayerArt],
	bake_scale: float,
	keep_image: bool = false,
	reader: Callable = Callable(),
	walls: Dictionary[StringName, Image] = {},
	_wall_shade: int = 0,
	recolour: Callable = Callable(),
	include: Array[StringName] = [],
	cross: Dictionary[StringName, PackedInt32Array] = {}
) -> IsoAtlas:
	var started: int = Time.get_ticks_usec()
	var atlas: IsoAtlas = IsoAtlas.new()
	var read: Callable = reader if reader.is_valid() else read_text
	var band: Dictionary[StringName, Image] = wall_band(walls)
	var rows: int = band_rows(band)
	if rows > WALL_BAND_ROWS_MAX:
		push_error("IsoAtlas: the wall band takes %d rows, over %d" % [rows, WALL_BAND_ROWS_MAX])
		band = {}
		rows = 0
	var plan: Plan = _collect(sheets, players, read, include, cross, not band.is_empty())
	var scale: float = _fit_pages(plan, bake_scale, band_cells(band))
	if scale > 0.0 and (not _packing_order(plan, PAGE_SORTED).is_empty() or rows > 0):
		atlas._bake(plan, scale, keep_image, band, recolour)
		atlas._band_rows = rows
		atlas._over_budget = scale < bake_scale or atlas.page_px(PAGE_SORTED).y > PAGE_BUDGET_PX
	atlas._bake_usec = Time.get_ticks_usec() - started
	return atlas


## Page `page` (`PAGE_SORTED` unless given) of a bake of `sheets` for `players` at `scale` itself
## (no scale is lowered), found from the frame files alone: nothing is rasterised but, with a
## `band` only, the sorted shadows' boxes (`shadow_box`) and the blobs (P687e: their building
## shadows are decoded or rasterised once per process, `_blobs`). Damage patches and sorted shadows
## count at `part_factor`. (0, 0) for a page past the first that has no frame.
## `tests/view/test_iso_atlas_budget.gd` pins the page budget of ADR 0027 section 4 with it.
static func planned_page(
	sheets: Array[IsoSheetDef],
	players: Array[IsoPlayerArt],
	scale: float,
	reader: Callable = Callable(),
	page: int = PAGE_SORTED,
	include: Array[StringName] = [],
	band: Dictionary[StringName, Image] = {},
	cross: Dictionary[StringName, PackedInt32Array] = {}
) -> Vector2i:
	var read: Callable = reader if reader.is_valid() else read_text
	var plan: Plan = _collect(sheets, players, read, include, cross, not band.is_empty())
	var order: Array[StringName] = _packing_order(plan, page)
	if order.is_empty() and page != PAGE_SORTED:
		return Vector2i.ZERO
	var cells: Array[Vector2i] = []
	if page == PAGE_SORTED:
		cells = band_cells(band)
	return page_size(
		_canvases(plan, order), scale, _factors(plan, order), _boxes(plan, order), cells
	)


## Which page `part` is on: `PAGE_UNSORTED` for the parts of `UNSORTED_PARTS` and for every part of
## an aircraft's sheet (`flies`), else `PAGE_SORTED`. `texture_for(part)` answers for a ground
## sheet; a sprite of a flyer takes its texture from its region (`texture_at`).
static func page_of(part: StringName, flies: bool = false) -> int:
	return PAGE_UNSORTED if flies or part in UNSORTED_PARTS else PAGE_SORTED


## The texels per px of the 2x art a canvas of `canvas` px really has at `scale`, per axis: the
## raster is rounded, so this is `raster_size / canvas`, not `scale`. A sprite draws at `0.5 /
## this` and its offset is `-origin * this`. `Vector2.ONE` for a zero canvas.
static func texels_per_px(canvas: Vector2i, scale: float) -> Vector2:
	if canvas.x <= 0 or canvas.y <= 0:
		return Vector2.ONE * scale
	return Vector2(raster_size(canvas, scale)) / Vector2(canvas)


## The crop of a frame whose tight box is `box` (canvas px) out of the raster of its canvas at
## `scale` (already times `part_factor`), in texels: the box's floor and ceil, grown by one texel
## when the raster is not the canvas, as `IsoSheetDef.boxes` says. The whole raster for a box that
## is the whole canvas. Integer maths, so the planned page and the bake agree.
@warning_ignore("integer_division")
static func trim_rect(canvas: Vector2i, box: Rect2i, scale: float) -> Rect2i:
	var raster: Vector2i = raster_size(canvas, scale)
	var x0: int = box.position.x * raster.x / canvas.x
	var y0: int = box.position.y * raster.y / canvas.y
	var x1: int = mini(raster.x, (box.end.x * raster.x + canvas.x - 1) / canvas.x)
	var y1: int = mini(raster.y, (box.end.y * raster.y + canvas.y - 1) / canvas.y)
	var crop: Rect2i = Rect2i(x0, y0, x1 - x0, y1 - y0)
	if raster != canvas:
		crop = crop.grow(1).intersection(Rect2i(Vector2i.ZERO, raster))
	return crop


## The size in texels the engine rasterises a canvas of `canvas` px (2x art) to at `scale`.
static func raster_size(canvas: Vector2i, scale: float) -> Vector2i:
	return Vector2i(maxi(1, roundi(canvas.x * scale)), maxi(1, roundi(canvas.y * scale)))


## The page `canvases` (2x art px, in packing order) take at `scale`, gutters included. `factors`
## (parallel to `canvases`, empty for all 1.0) is each canvas's `part_factor`, `boxes` (empty for
## none) each frame's tight box, whose `trim_rect` is what the cell holds. `band` (padded cells,
## `band_cells`) shares the layout of the frames (`RuntimeAtlas.joint_layout`, P744).
static func page_size(
	canvases: Array[Vector2i],
	scale: float,
	factors: Array[float] = [],
	boxes: Array[Rect2i] = [],
	band: Array[Vector2i] = []
) -> Vector2i:
	assert(factors.is_empty() or factors.size() == canvases.size(), "one factor per canvas")
	assert(boxes.is_empty() or boxes.size() == canvases.size(), "one box per canvas")
	var cells: Array[Vector2i] = []
	for at: int in canvases.size():
		var factor: float = factors[at] if at < factors.size() else 1.0
		var raster: Vector2i = raster_size(canvases[at], scale * factor)
		if at < boxes.size():
			raster = trim_rect(canvases[at], boxes[at], scale * factor).size
		cells.append(RuntimeAtlas.cell_size(raster))
	var places: Array[Vector2i] = []
	var band_places: Array[Vector2i] = []
	return RuntimeAtlas.joint_layout(cells, band, PAGE_MAX_PX, places, band_places)


## The scale a bake gets when every page must fit: the lowest of `fit_scale` of each page (an empty
## page fits at the requested scale), so the rule the tests pin is the one a match runs.
static func _fit_pages(plan: Plan, requested: float, band: Array[Vector2i] = []) -> float:
	var scale: float = requested
	var no_band: Array[Vector2i] = []
	for page: int in PAGES:
		var order: Array[StringName] = _packing_order(plan, page)
		scale = minf(
			scale,
			fit_scale(
				_canvases(plan, order),
				requested,
				_factors(plan, order),
				_boxes(plan, order),
				0,
				band if page == PAGE_SORTED else no_band
			)
		)
	return scale


## The scale a bake of `canvases` gets when `requested`: see the class comment. 0.0 when none.
static func fit_scale(
	canvases: Array[Vector2i],
	requested: float,
	factors: Array[float] = [],
	boxes: Array[Rect2i] = [],
	reserve: int = 0,
	band: Array[Vector2i] = []
) -> float:
	assert(factors.is_empty() or factors.size() == canvases.size(), "one factor per canvas")
	var scale: float = requested
	while scale >= MIN_SCALE:
		var page: Vector2i = page_size(canvases, scale, factors, boxes, band)
		if page.x <= PAGE_MAX_PX and page.y + reserve <= PAGE_MAX_PX:
			return scale
		scale *= SCALE_STEP
	return 0.0


## How much of the bake scale a frame of `part` is rasterised at: DAMAGE_SCALE for a damage patch,
## SORTED_SHADOW_FACTOR for a sorted shadow, else 1.0. Frame-path safe: comparisons only.
static func part_factor(part: StringName) -> float:
	if part == SORTED_SHADOW:
		return SORTED_SHADOW_FACTOR
	return DAMAGE_SCALE if part in DAMAGE_PARTS else 1.0


## The sheet part whose art a baked part shows: `SHADOW` for `SORTED_SHADOW`, else `part` itself.
## A sprite of a sorted shadow takes its canvas and origin from it (`WorldSort.dress`).
static func art_part(part: StringName) -> StringName:
	return SHADOW if part == SORTED_SHADOW else part


## The requested texels per px of the 2x art for `part` (`bake_scale * part_factor`); 0.0 for an
## empty atlas. The raster rounds each axis, so a sprite sizes itself per axis from
## `raster_size` (see `WorldSort.dress`), not from this number alone.
func part_scale(part: StringName) -> float:
	return _scale * part_factor(part)


## The first body row, in texels, below a cut `cut` art px down a canvas `canvas_h` art px tall
## whose raster is `region_h` texels tall: the integer ceil of `cut * region_h / canvas_h`.
@warning_ignore("integer_division")
static func body_cut_row(cut: int, canvas_h: int, region_h: int) -> int:
	return (cut * region_h + canvas_h - 1) / canvas_h


## The region of frame `frame` of a part, in texels of `texture()`: `dir` is the frame's `d<NN>`
## number as `IsoSheetDef.directions()` lists it (-1 for a building's body or `anim`), `player` the
## index of the player in the array given to `build`. An empty Rect2i for a frame the player's
## faction lacks and for a `frame` the part does not have. Builds a key: not for a frame change.
func region(
	art_id: StringName, part: StringName, dir: int, player: int = 0, frame: int = 0
) -> Rect2i:
	return frame_region(base(art_id, part, dir, player), frame)


## The index of frame 0 of (`art_id`, `part`, `dir`) for `player` in the region table, -1 for a
## frame the player's faction lacks. Builds one key, so a caller asks when a sprite is dressed or
## its direction changes and keeps the number. A base belongs to the atlas it came from: a new
## bake (`WorldSort.sync`) makes a new atlas, so a caller asks again when it dresses its sprites.
func base(art_id: StringName, part: StringName, dir: int, player: int = 0) -> int:
	return _index.get(_key(player, art_id, part, dir), -1)


## How many frames the group at `base_index` has: what a caller wraps its frame number by. 0 for
## no base (-1) and for an index that is no base.
func frame_count_at(base_index: int) -> int:
	return _spans[base_index] if base_index >= 0 and base_index < _spans.size() else 0


## The region of frame `frame` of the group at `base_index` (see `base`): one table read, no
## string. An empty Rect2i for no base (-1) and for a frame the group does not have.
func frame_region(base_index: int, frame: int) -> Rect2i:
	if frame < 0 or frame >= frame_count_at(base_index):
		return Rect2i()
	return _table[base_index + frame]


## The sprite offset of frame `frame` of the group at `base_index`, texels: the crop's top-left
## minus the part's origin times its texels per px, so that a sprite drawing the region at `0.5 /
## texels` lies where the whole canvas would. A table read. (0, 0) for no such frame.
func frame_offset(base_index: int, frame: int) -> Vector2:
	if frame < 0 or frame >= frame_count_at(base_index):
		return Vector2.ZERO
	return _offsets[base_index + frame]


## The texture of page `page` (`PAGE_SORTED` unless given); null for a page with no frame. A region
## lies in the texels of its own page: see the class comment.
func texture(page: int = PAGE_SORTED) -> ImageTexture:
	return _pages[page].texture()


## The texture of the page `part` is on (`page_of`).
func texture_for(part: StringName) -> ImageTexture:
	return texture(page_of(part))


## The texture of the page the frame group at `base_index` (see `base`) is on: what a sprite showing
## a region of that group must draw from. The sorted page's for no base (-1).
func texture_at(base_index: int) -> ImageTexture:
	if base_index < 0 or base_index >= _table_page.size():
		return texture()
	return _page_textures[_table_page[base_index]]


## The textures of the pages that have a frame.
func textures() -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	for page: int in PAGES:
		if texture(page) != null:
			found.append(texture(page))
	return found


## The CPU-side page `page`, for tests: empty unless `build` got `keep_image`.
func image(page: int = PAGE_SORTED) -> Image:
	return _pages[page].image()


## The band of `walls` (piece key -> its image): each piece lit only (P742). The dim state is not
## on the page: it is the piece's draw colour, `IsoAtlas.state_colour`, the fog's
## black over the texel.
## The entries lie tallest first (height descending, then the band key), the order `RuntimeAtlas`
## packs them in, whatever size each piece has.
static func wall_band(walls: Dictionary[StringName, Image]) -> Dictionary[StringName, Image]:
	var made: Dictionary[StringName, Image] = {}
	for key: StringName in walls:
		var image: Image = walls[key]
		if image == null or image.is_empty():
			continue
		made[StringName(WALL_LIT + key)] = image
	var order: Array[StringName] = made.keys()
	order.sort_custom(
		func(a: StringName, b: StringName) -> bool:
			var ha: int = made[a].get_height()
			var hb: int = made[b].get_height()
			return ha > hb or (ha == hb and String(a) < String(b))
	)
	var band: Dictionary[StringName, Image] = {}
	for key: StringName in order:
		band[key] = made[key]
	return band


## The padded cells of `band`, in its order: what the page's layout packs.
static func band_cells(band: Dictionary[StringName, Image]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for key: StringName in band:
		cells.append(RuntimeAtlas.cell_size(band[key].get_size()))
	return cells


## The rows a band takes under the sheets' frames (its shelves, gutters included): the measure of
## `RuntimeAtlas.band_layout`, the packing the page's band gets.
static func band_rows(band: Dictionary[StringName, Image]) -> int:
	var cells: Array[Vector2i] = []
	for key: StringName in band:
		cells.append(RuntimeAtlas.cell_size(band[key].get_size()))
	var places: Array[Vector2i] = []
	return RuntimeAtlas.band_layout(cells, PAGE_MAX_PX, places).y if not cells.is_empty() else 0


## The region of wall piece `key` (`TerrainKitDef.key`) on `PAGE_SORTED`; empty for a piece the
## band does not hold. Lit and dim share it (the dim state is a draw colour).
func wall_region(key: StringName) -> Rect2i:
	return _pages[PAGE_SORTED].region(StringName(WALL_LIT + key))


## The draw colour of a piece under the fog's explored alpha `shade` (P742): white lit; dim is
## `k + a * fog / WALL_MEAN` per channel (P215, ADR 0053 A6), `a = shade / 255` and `k = 1 - a`:
## the dark factor of the old dim copy plus the fog's colour added back as a multiply, so a wall
## goes toward `fog_rgb` as the fog does (a wall's mean grey is `WALL_MEAN`). A black `fog_rgb`
## gives `(k, k, k, 1)`, the old dim.
static func state_colour(dim: bool, shade: int, fog_rgb: Color = Color.BLACK) -> Color:
	if not dim:
		return Color.WHITE
	var a: float = clampf(shade / 255.0, 0.0, 1.0)
	var k: float = 1.0 - a
	var gain: float = a / WALL_MEAN
	return Color(
		minf(k + fog_rgb.r * gain, 1.0),
		minf(k + fog_rgb.g * gain, 1.0),
		minf(k + fog_rgb.b * gain, 1.0),
		1.0
	)


## Whether the bake passed `PAGE_BUDGET_PX` on the sorted page or had to lower its scale.
func over_budget() -> bool:
	return _over_budget


## How many rows the wall band takes on the sorted page, 0 with no walls.
func wall_band_rows() -> int:
	return _band_rows


## The scale the match got, 0.0 for an empty atlas.
func bake_scale() -> float:
	return _scale


## The size of page `page` in texels, (0, 0) for a page with no frame.
func page_px(page: int = PAGE_SORTED) -> Vector2i:
	var texture_of: ImageTexture = texture(page)
	return Vector2i(texture_of.get_size()) if texture_of != null else Vector2i.ZERO


## How long `build` took, ms (the phone card's `atlas_bake_ms`).
func bake_ms() -> float:
	return _bake_usec / 1000.0


func is_empty() -> bool:
	return texture() == null


## The pages' sizes as one text, `4096x2659 + 4096x1040`: the pages in order, those with a frame
## only. "none" for an empty atlas.
func pages_text() -> String:
	var sizes: Array[String] = []
	for page: int in PAGES:
		if texture(page) != null:
			sizes.append("%dx%d" % [page_px(page).x, page_px(page).y])
	return " + ".join(sizes) if not sizes.is_empty() else "none"


## The bake in one console line, `atlas_bake_ms 312.4 | page 4096x2659 + 4096x1040 at 1.000` (the
## perf arena prints the same shape), for the log of CI and the console of the web preview.
func report() -> String:
	var shape: String = "none" if is_empty() else "%s at %.3f" % [pages_text(), _scale]
	return "atlas_bake_ms %.1f | page %s" % [bake_ms(), shape]


## How many frame keys (strings) the class has built: the hook behind the test that a frame change
## builds none.
static func keys_built() -> int:
	return _keys_built


static func _key(player: int, art_id: StringName, part: StringName, dir: int) -> StringName:
	_keys_built += 1
	return StringName("%d/%s/%s/%d" % [player, art_id, part, dir])


## The text of the file at `path`, "" when there is none.
static func read_text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## What to rasterise, found before anything is: a slot per distinct baked frame. A player bakes the
## sheets of its own faction and the neutral ones, and a sheet of another faction where `cross`
## names the player for its art id (B35: a mission's neutral or claimed vehicle of the other side).
## `sorted_shadows` adds each ground rig's `SORTED_SHADOW` frames (P687d: a relief map's build).
static func _collect(
	sheets: Array[IsoSheetDef],
	players: Array[IsoPlayerArt],
	read: Callable,
	include: Array[StringName] = [],
	cross: Dictionary[StringName, PackedInt32Array] = {},
	sorted_shadows: bool = false
) -> Plan:
	var plan: Plan = Plan.new()
	for player: int in players.size():
		var art: IsoPlayerArt = players[player]
		if art == null or not art.is_valid():
			push_error("IsoAtlas: player %d has no valid art (a faction and two triads)" % player)
			continue
		for sheet: IsoSheetDef in sheets:
			if sheet.mission_only and sheet.art_id not in include:
				continue
			var crossed: bool = cross.has(sheet.art_id) and player in cross[sheet.art_id]
			if sheet.faction == art.faction or sheet.faction == NEUTRAL or crossed:
				_collect_sheet(plan, sheet, art, player, read)
				if sorted_shadows and has_sorted_shadow(sheet):
					_collect_sorted_shadow(plan, sheet, art, player, read)
	if sorted_shadows:
		_collect_blobs(plan, sheets, players.size(), read, include)
	return plan


## The `BLOB_ART` frames (P687e): one blob per footprint among `sheets`' grounded buildings, a
## slot of its own shared by all `players`, keyed for each player like a frame of a neutral sheet.
static func _collect_blobs(
	plan: Plan, sheets: Array[IsoSheetDef], players: int, read: Callable, include: Array[StringName]
) -> void:
	var by_foot: Dictionary[int, Array] = {}
	for sheet: IsoSheetDef in sheets:
		if sheet.footprint <= 0 or sheet.flies() or not sheet.has_part(SHADOW):
			continue
		if sheet.mission_only and sheet.art_id not in include:
			continue
		if not by_foot.has(sheet.footprint):
			by_foot[sheet.footprint] = []
		by_foot[sheet.footprint].append(sheet)
	var feet: Array[int] = by_foot.keys()
	feet.sort()
	for foot: int in feet:
		var paths: PackedStringArray = PackedStringArray()
		for sheet: IsoSheetDef in by_foot[foot]:
			paths.append(sheet.path(SHADOW, -1))
		var made: String = "|".join(paths)
		if not _blobs.has(made):
			_blobs[made] = _blob_of(by_foot[foot], read, made)
		var blob: Image = _blobs[made]
		if blob == null:
			continue
		var slot: StringName = StringName("blob:%d" % foot)
		plan.images[slot] = blob
		plan.blob_feet[slot] = foot
		plan.sizes[slot] = blob.get_size()
		var used: Rect2i = blob.get_used_rect()
		plan.boxes[slot] = used.grow(1).intersection(Rect2i(Vector2i.ZERO, blob.get_size()))
		plan.origins[slot] = _blob_origins[made]
		plan.parts[slot] = SORTED_SHADOW
		plan.pages[slot] = PAGE_SORTED
		for player: int in players:
			plan.keys.append(_key(player, BLOB_ART, SORTED_SHADOW, foot))
			plan.spans.append(1)
			plan.slots.append(slot)


## The blob of `sheets` (one footprint's buildings): the mean of the shadows that read, each at
## its sheet's shadow origin; null when none reads. Keeps its origin under `made`.
static func _blob_of(sheets: Array, read: Callable, made: String) -> Image:
	var shadows: Array[Image] = []
	var origins: Array[Vector2i] = []
	for sheet: IsoSheetDef in sheets:
		var image: Image = ShadowBlob.shadow_image(sheet, read)
		if image != null:
			shadows.append(image)
			origins.append(sheet.origin(SHADOW))
	if shadows.is_empty():
		return null
	_blob_origins[made] = ShadowBlob.origin(shadows, origins)
	return ShadowBlob.image(shadows, origins)


## Whether a build with sorted shadows bakes a `SORTED_SHADOW` copy for `sheet`: a ground rig (no
## footprint, not a flyer) with a `SHADOW` part.
static func has_sorted_shadow(sheet: IsoSheetDef) -> bool:
	return sheet.footprint == 0 and not sheet.flies() and sheet.has_part(SHADOW)


## The `SORTED_SHADOW` frames of `sheet` (P687d): one group per direction of
## `SORTED_SHADOW_DIRECTIONS`, each the first frame of the sheet's `SHADOW` in that direction, in
## a slot of its own (the unsorted shadow keeps its slot on `PAGE_UNSORTED`), trimmed to its
## drawn box (`shadow_box`).
static func _collect_sorted_shadow(
	plan: Plan, sheet: IsoSheetDef, art: IsoPlayerArt, player: int, read: Callable
) -> void:
	for dir: int in sorted_shadow_dirs():
		plan.keys.append(_key(player, sheet.art_id, SORTED_SHADOW, dir))
		plan.spans.append(1)
		var path: String = sheet.path(SHADOW, dir) if sheet.has_frame(SHADOW, dir) else ""
		var art_slot: StringName = &""
		if path != "":
			art_slot = _svg_slot(plan, art, path, player, read)
		if art_slot == &"":
			plan.slots.append(&"")
			continue
		var slot: StringName = StringName("sorted:" + art_slot)
		plan.texts[slot] = plan.texts[art_slot]
		plan.sizes[slot] = sheet.frame_size(SHADOW)
		plan.boxes[slot] = shadow_box(path, plan.texts[slot], sheet.frame_size(SHADOW))
		plan.origins[slot] = sheet.origin(SHADOW)
		plan.parts[slot] = SORTED_SHADOW
		plan.pages[slot] = PAGE_SORTED
		plan.slots.append(slot)


## The `d<NN>` directions of a sorted shadow: every `DIRECTIONS / SORTED_SHADOW_DIRECTIONS`-th.
static func sorted_shadow_dirs() -> PackedInt32Array:
	var dirs: PackedInt32Array = PackedInt32Array()
	for at: int in SORTED_SHADOW_DIRECTIONS:
		@warning_ignore("integer_division")
		dirs.append(at * (16 / SORTED_SHADOW_DIRECTIONS))
	return dirs


## The drawn box of the shadow frame at `path` (its SVG `text`, canvas `canvas` px), canvas px: the
## used rect of a raster at 1.0, grown by 1 px and kept in the canvas, so `trim_rect` crops it as it
## crops a sorted frame's box. A sheet has no boxes for its shadows (`IsoSheetDef.has_boxes`), so
## it is measured once per file and kept for the process. The whole canvas when it does not
## rasterise or is clear.
static func shadow_box(path: String, text: String, canvas: Vector2i) -> Rect2i:
	if _shadow_boxes.has(path):
		return _shadow_boxes[path]
	var whole: Rect2i = Rect2i(Vector2i.ZERO, canvas)
	var box: Rect2i = whole
	var image: Image = Image.new()
	if image.load_svg_from_string(text, 1.0) == OK and image.get_size() == canvas:
		var used: Rect2i = image.get_used_rect()
		if used.has_area():
			box = used.grow(1).intersection(whole)
	_shadow_boxes[path] = box
	return box


## Every frame of every part and direction of `sheet`: a slot per frame of a group, `&""` for a
## frame with no text, so the group keeps its length and its later frames their index.
static func _collect_sheet(
	plan: Plan, sheet: IsoSheetDef, art: IsoPlayerArt, player: int, read: Callable
) -> void:
	for part_name: String in sheet.parts:
		var part: StringName = StringName(part_name)
		var count: int = maxi(sheet.frame_count(part), 1)  # A sheet that says 0 has the one frame.
		for dir: int in sheet.directions(part):
			plan.keys.append(_key(player, sheet.art_id, part, dir))
			plan.spans.append(count)
			for frame: int in count:
				var path: String = sheet.path(part, dir, frame)
				var slot: StringName = (
					_png_slot(plan, path, player if sheet.keyed(part) else -1)
					if sheet.png
					else _svg_slot(plan, art, path, player, read)
				)
				if slot == &"":
					plan.slots.append(&"")
					continue
				plan.sizes[slot] = sheet.frame_size(part)
				# Only the sorted page is trimmed: page 2 (shadows, flyers) stays as it is.
				plan.boxes[slot] = Rect2i(Vector2i.ZERO, sheet.frame_size(part))
				if page_of(part, sheet.flies()) == PAGE_SORTED:
					plan.boxes[slot] = sheet.frame_box(part, dir, frame)
				plan.origins[slot] = sheet.origin(part)
				plan.parts[slot] = part
				plan.pages[slot] = page_of(part, sheet.flies())
				plan.slots.append(slot)
				if sheet.footprint > 0 and part in BuildingMasks.PARTS:
					plan.masked[slot] = StringName(plan.pngs.get(slot, slot))


## The slot of an SVG frame, its recoloured text in `plan`; `&""` for a file with no text.
static func _svg_slot(
	plan: Plan, art: IsoPlayerArt, path: String, player: int, read: Callable
) -> StringName:
	var text: String = read.call(path)
	if text.is_empty():
		push_error("IsoAtlas: no SVG text at %s" % path)
		return &""
	var baked: String = art.recolour(text)
	# What no key colour touches is the same for every player: one slot for all.
	var slot: StringName = StringName(path if baked == text else "%d:%s" % [player, path])
	plan.texts[slot] = baked
	return slot


## The slot of a PNG frame: `player`'s own when the part is keyed, else -1 and one for all, named
## as an SVG frame's would be; `&""` for a missing file.
static func _png_slot(plan: Plan, path: String, player: int) -> StringName:
	if not FileAccess.file_exists(path):
		push_error("IsoAtlas: no PNG at %s" % path)
		return &""
	var slot: StringName = StringName(path if player < 0 else "%d:%s" % [player, path])
	plan.pngs[slot] = path
	plan.owners[slot] = player
	return slot


## The image of the PNG at `path`, RGBA8; null when it does not decode.
static func read_png(path: String) -> Image:
	var image: Image = Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image


## Every PNG slot of `plan`, decoded once per file; each player's keyed frames recoloured as one
## strip by `recolour` (strip, player -> image), left in the sentinel without it.
static func _decode_pngs(plan: Plan, recolour: Callable) -> Dictionary[StringName, Image]:
	var files: Dictionary[String, Image] = {}
	var images: Dictionary[StringName, Image] = {}
	var keyed: Dictionary[int, Array] = {}  # Player -> its keyed slots, in plan order.
	for slot: StringName in plan.pngs:
		var path: String = plan.pngs[slot]
		if not files.has(path):
			files[path] = read_png(path)
		images[slot] = files[path]
		if plan.owners[slot] >= 0 and files[path] != null:
			if not keyed.has(plan.owners[slot]):
				keyed[plan.owners[slot]] = []
			keyed[plan.owners[slot]].append(slot)
	if not recolour.is_valid():
		return images
	for player: int in keyed:
		var cells: Array[Vector2i] = []
		for slot: StringName in keyed[player]:
			cells.append(images[slot].get_size())
		var places: Array[Vector2i] = []
		var size: Vector2i = RuntimeAtlas.layout(cells, PAGE_MAX_PX, places)
		var strip: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		for at: int in cells.size():
			var source: Image = images[keyed[player][at]]
			strip.blit_rect(source, Rect2i(Vector2i.ZERO, cells[at]), places[at])
		var done: Image = recolour.call(strip, player) as Image
		if done == null or done.get_size() != size:
			push_error("IsoAtlas: the recolour of player %d failed; it stays keyed" % player)
			continue
		for at: int in cells.size():
			images[keyed[player][at]] = done.get_region(Rect2i(places[at], cells[at]))
	return images


## The slots of `plan`, tallest raster first (ties by name): the order `RuntimeAtlas.layout`
## packs them, for page `page` (`plan.pages`).
static func _packing_order(plan: Plan, page: int) -> Array[StringName]:
	var order: Array[StringName] = []
	for slot: StringName in plan.sizes:
		if plan.pages[slot] == page:
			order.append(slot)
	order.sort_custom(
		func(a: StringName, b: StringName) -> bool:
			var ha: float = plan.boxes[a].size.y * part_factor(plan.parts[a])
			var hb: float = plan.boxes[b].size.y * part_factor(plan.parts[b])
			return ha > hb or (ha == hb and String(a) < String(b))
	)
	return order


static func _factors(plan: Plan, order: Array[StringName]) -> Array[float]:
	var factors: Array[float] = []
	for slot: StringName in order:
		factors.append(part_factor(plan.parts[slot]))
	return factors


static func _canvases(plan: Plan, order: Array[StringName]) -> Array[Vector2i]:
	var canvases: Array[Vector2i] = []
	for slot: StringName in order:
		canvases.append(plan.sizes[slot])
	return canvases


static func _boxes(plan: Plan, order: Array[StringName]) -> Array[Rect2i]:
	var boxes: Array[Rect2i] = []
	for slot: StringName in order:
		boxes.append(plan.boxes[slot])
	return boxes


## Rasterises every page's slots at `scale` and packs them; every frame gets its slot's region and
## its page (`_table_page`).
func _bake(
	plan: Plan,
	scale: float,
	keep_image: bool,
	band: Dictionary[StringName, Image] = {},
	recolour: Callable = Callable()
) -> void:
	var no_band: Dictionary[StringName, Image] = {}
	var decoded: Dictionary[StringName, Image] = _decode_pngs(plan, recolour)
	for page: int in PAGES:
		var order: Array[StringName] = _packing_order(plan, page)
		if not order.is_empty() or (page == PAGE_SORTED and not band.is_empty()):
			var page_band: Dictionary[StringName, Image] = band if page == PAGE_SORTED else no_band
			var rasters: Dictionary[StringName, Image] = _rasterise(plan, order, scale, decoded)
			for slot: StringName in order:
				if plan.masked.has(slot):
					masks.read(plan.masked[slot], rasters[slot])
			_pages[page] = RuntimeAtlas.build_images(rasters, PAGE_MAX_PX, keep_image, page_band)
	_scale = scale if texture() != null else 0.0
	for page: int in PAGES:
		_page_textures[page] = texture(page)
	var offsets: Dictionary[StringName, Vector2] = _slot_offsets(plan, scale)
	for slot: StringName in plan.blob_feet:
		blob_canvases[plan.blob_feet[slot]] = plan.sizes[slot]
	var at: int = 0
	for group: int in plan.keys.size():
		var span: int = plan.spans[group]
		_index[plan.keys[group]] = _table.size()
		for frame: int in span:
			_spans.append(span if frame == 0 else 0)
			var slot: StringName = plan.slots[at + frame]
			var page: int = plan.pages[slot] if slot != &"" else PAGE_SORTED
			if plan.masked.has(slot):
				masks.put(_table.size(), plan.masked[slot])
			_table_page.append(page)
			_table.append(_pages[page].region(slot))
			_offsets.append(offsets.get(slot, Vector2.ZERO))
		at += span


## The sprite offset of every slot at `scale`: the crop's top-left minus the origin in texels.
static func _slot_offsets(plan: Plan, scale: float) -> Dictionary[StringName, Vector2]:
	var offsets: Dictionary[StringName, Vector2] = {}
	for slot: StringName in plan.sizes:
		var factor_scale: float = scale * part_factor(plan.parts[slot])
		var crop: Rect2i = trim_rect(plan.sizes[slot], plan.boxes[slot], factor_scale)
		var texels: Vector2 = texels_per_px(plan.sizes[slot], factor_scale)
		offsets[slot] = Vector2(crop.position) - Vector2(plan.origins[slot]) * texels
	return offsets


## The slots of `order` rasterised at `scale` (a failed one is null, which RuntimeAtlas reports); a
## PNG slot is its `decoded` image, resized with Lanczos below scale 1.0.
static func _rasterise(
	plan: Plan, order: Array[StringName], scale: float, decoded: Dictionary[StringName, Image] = {}
) -> Dictionary[StringName, Image]:
	var images: Dictionary[StringName, Image] = {}
	for slot: StringName in order:
		var image: Image = Image.new()
		var factor_scale: float = scale * part_factor(plan.parts[slot])
		if plan.images.has(slot):  # A blob (P687e): made at 1.0, sized like a PNG frame.
			var source: Image = plan.images[slot]
			var raster: Vector2i = raster_size(plan.sizes[slot], factor_scale)
			image = source if source.get_size() == raster else ArtResize.lanczos(source, raster)
		elif plan.pngs.has(slot):
			image = _sized_png(
				decoded.get(slot), raster_size(plan.sizes[slot], factor_scale), scale
			)
		elif image.load_svg_from_string(plan.texts[slot], factor_scale) != OK:
			image = null
		if image != null and plan.boxes[slot] != Rect2i(Vector2i.ZERO, plan.sizes[slot]):
			# Crop out of the untrimmed raster, never a re-render of a cropped viewBox.
			image = image.get_region(trim_rect(plan.sizes[slot], plan.boxes[slot], factor_scale))
		images[slot] = image
	return images


## A copy of `image` at `raster`: Lanczos on premultiplied alpha below bake scale 1.0
## (`ArtResize.lanczos`, so the clear texels bring no dark rim in, B14); at 1.0 or more it must be
## the raster already (the sheet's canvas at its part's factor), else it is refused (null).
static func _sized_png(image: Image, raster: Vector2i, scale: float) -> Image:
	if image == null or image.get_size() == raster:
		return image
	if scale >= 1.0:
		push_error("IsoAtlas: a PNG frame is %s, its raster is %s" % [image.get_size(), raster])
		return null
	return ArtResize.lanczos(image, raster)


## The frames of one build: slot (a baked frame) -> its SVG text and its canvas in 2x art px, and
## the groups in the order found, each a key (player, art id, part, direction), its frame count
## and the slot of each of its frames, group after group.
class Plan:
	var texts: Dictionary[StringName, String] = {}
	var pngs: Dictionary[StringName, String] = {}  ## A PNG slot -> its file.
	var images: Dictionary[StringName, Image] = {}  ## A slot made in memory (a blob) -> its image.
	var blob_feet: Dictionary[StringName, int] = {}  ## A blob's slot -> its footprint (P687e).
	var masked: Dictionary[StringName, StringName] = {}  ## A slot with a mask -> its file.
	var owners: Dictionary[StringName, int] = {}  ## A PNG slot -> its player, -1 when shared.
	var sizes: Dictionary[StringName, Vector2i] = {}
	var parts: Dictionary[StringName, StringName] = {}  ## Slot -> the part it is a frame of.
	var pages: Dictionary[StringName, int] = {}  ## Slot -> its page (`page_of`).
	var boxes: Dictionary[StringName, Rect2i] = {}  ## Slot -> its tight box (the canvas if none).
	var origins: Dictionary[StringName, Vector2i] = {}  ## Slot -> `IsoSheetDef.origin` of its part.
	var keys: Array[StringName] = []
	var spans: PackedInt32Array = PackedInt32Array()
	var slots: Array[StringName] = []
