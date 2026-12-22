class_name WallPieces
extends RefCounted
## The relief pieces of `WallLayer` as `RenderingServer` canvas items (plan P741, ADR 0027
## amendment P740): one item per piece under its row node's canvas item, at the draw index of
## its turn in that row (today's child order: face, top, rim; props after the cell's pieces; trees
## back to front), so a row draws what its `Sprite2D` children drew, pixel for pixel: the same
## transform (position, `WorldSort.ART_SCALE`), the same rect (`offset`, the region's size), the
## same page, no material, `clip_uv` off as `Sprite2D`'s default. The item itself is never tinted;
## the fog state is the colour of the draw command (P742): white lit, `IsoAtlas.state_colour` dim,
## one region for both. A state write is one command set: hide, or clear and draw the new colour.
## Items are not nodes, so `clear` frees every one; `live` counts what this set owns and `owned`
## what all sets own (0 after a match).
## View only.

## Items alive over every set, for the exit check.
static var _owned: int = 0

var _texture: Texture2D
var _items: Array[RID] = []
var _keys: Array[StringName] = []
var _rows: Array[Node2D] = []
var _at: PackedVector2Array = PackedVector2Array()  ## Row-local position.
var _offset: PackedVector2Array = PackedVector2Array()
var _index: PackedInt32Array = PackedInt32Array()  ## Draw index in the row.
var _region: Array[Rect2] = []  ## The region shown; empty while hidden.
var _colour: PackedColorArray = PackedColorArray()  ## The colour the region is drawn in.
var _shown: PackedByteArray = PackedByteArray()
var _next: Dictionary[Node2D, int] = {}  ## Row -> the draw index of its next piece.


## Items alive over every set.
static func owned() -> int:
	return _owned


## The page every piece draws from.
func use_texture(texture: Texture2D) -> void:
	_texture = texture


## A hidden piece `key` in `row` at `at` (row-local px), its rect from `offset`; returns its index.
func add(row: Node2D, key: StringName, at: Vector2, offset: Vector2) -> int:
	var item: RID = RenderingServer.canvas_item_create()
	_owned += 1
	RenderingServer.canvas_item_set_parent(item, row.get_canvas_item())
	var index: int = _next.get(row, 0)
	_next[row] = index + 1
	RenderingServer.canvas_item_set_draw_index(item, index)
	var scale: Vector2 = Vector2(WorldSort.ART_SCALE, WorldSort.ART_SCALE)
	RenderingServer.canvas_item_set_transform(item, Transform2D(0.0, scale, 0.0, at))
	RenderingServer.canvas_item_set_visible(item, false)
	# A piece follows its node's nearest filter: the crest shadows' group (row 254).
	if row.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST:
		RenderingServer.canvas_item_set_default_texture_filter(
			item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		)
	_items.append(item)
	_keys.append(key)
	_rows.append(row)
	_at.append(at)
	_offset.append(offset)
	_index.append(index)
	_region.append(Rect2())
	_colour.append(Color.WHITE)
	_shown.append(0)
	return _items.size() - 1


## Shows piece `piece` with `region` of the page drawn in `colour`; the same pair again writes
## nothing. Whether it wrote.
func show_region(piece: int, region: Rect2, colour: Color = Color.WHITE) -> bool:
	if _shown[piece] == 1 and _region[piece] == region and _colour[piece] == colour:
		return false
	var item: RID = _items[piece]
	if _region[piece] != region or _colour[piece] != colour:
		RenderingServer.canvas_item_clear(item)
		var rect: Rect2 = Rect2(_offset[piece], region.size)
		RenderingServer.canvas_item_add_texture_rect_region(
			item, rect, _texture.get_rid(), region, colour, false, false
		)
		_region[piece] = region
		_colour[piece] = colour
	if _shown[piece] == 0:
		RenderingServer.canvas_item_set_visible(item, true)
		_shown[piece] = 1
	return true


## Hidden piece `piece` becomes piece `key` in `row` at `at`, over what the row holds; its canvas
## and its offset stay, so the key is of the same size.
func reuse(piece: int, row: Node2D, key: StringName, at: Vector2) -> void:
	var item: RID = _items[piece]
	var index: int = _next.get(row, 0)
	_next[row] = index + 1
	RenderingServer.canvas_item_set_parent(item, row.get_canvas_item())
	RenderingServer.canvas_item_set_draw_index(item, index)
	var scale: Vector2 = Vector2(WorldSort.ART_SCALE, WorldSort.ART_SCALE)
	RenderingServer.canvas_item_set_transform(item, Transform2D(0.0, scale, 0.0, at))
	_keys[piece] = key
	_rows[piece] = row
	_at[piece] = at
	_index[piece] = index


## Makes piece `piece` another key of the same canvas size; it draws at its next `show_region`.
func rekey(piece: int, to: StringName) -> void:
	_keys[piece] = to


## Makes piece `piece` another key of the same canvas size; it draws at its next `show_region`.
func rekey(piece: int, to: StringName) -> void:
	_keys[piece] = to


func hide(piece: int) -> void:
	if _shown[piece] == 1:
		RenderingServer.canvas_item_set_visible(_items[piece], false)
		_shown[piece] = 0


## Frees every item; the set is empty after.
func clear() -> void:
	for item: RID in _items:
		RenderingServer.free_rid(item)
	_owned -= _items.size()
	_items.clear()
	_keys.clear()
	_rows.clear()
	_at.clear()
	_offset.clear()
	_index.clear()
	_region.clear()
	_colour.clear()
	_shown.clear()
	_next.clear()


func count() -> int:
	return _items.size()


## Piece `piece` as the fields a `Sprite2D` had (tests and the sandbox): `row`, `position`,
## `offset`, `scale`, `texture`, `region_rect`, `visible`, `key`, `draw_index`, `item`, and
## `colour` (the draw colour; the item itself is untinted).
func describe(piece: int) -> Dictionary:
	return {
		"row": _rows[piece],
		"position": _at[piece],
		"offset": _offset[piece],
		"scale": Vector2(WorldSort.ART_SCALE, WorldSort.ART_SCALE),
		"texture": _texture,
		"region_rect": _region[piece],
		"colour": _colour[piece],
		"visible": _shown[piece] == 1,
		"key": _keys[piece],
		"draw_index": _index[piece],
		"item": _items[piece],
	}


func key(piece: int) -> StringName:
	return _keys[piece]
