class_name RockLayer
extends Node2D
## The rock outcrops of a map look (plan row P656c2b round 4): a flat sublayer of `GroundLayer`
## between its edge and its field layers that draws every `RockScatter` place (large outcrops and,
## where they do not fit, small ones) as one region of the kit page, back to front, in one canvas
## item. Static: it is drawn again only when the map's
## terrain changes, so it costs nothing a frame. A kit without `rock/outcrop` pieces draws none.

const KIT_SCALE: float = 0.5  ## A kit piece is a 128 x 64 diamond drawn at half size.

var _texture: Texture2D = null
var _rects: Array[Rect2] = []  ## Per outcrop, where it is drawn (layer px).
var _regions: Array[Rect2] = []  ## Per outcrop, its region of the kit page.


## Places the outcrops of the map: `terrain` and its size and symmetry are the snapshot's static
## map cells, `rock` the index of rock among the terrain ids. Clears the layer when the kit has no
## outcrop pieces or the page does not hold them.
func build(
	art: GroundAtlas,
	kit: TerrainKitDef,
	terrain: PackedByteArray,
	cols: int,
	rows: int,
	rock: int,
	symmetry: int
) -> void:
	_rects.clear()
	_regions.clear()
	_texture = null
	var regions: Array[Rect2i] = _regions_of(art, kit, RockScatter.OUTCROP)
	var small: Array[Rect2i] = _regions_of(art, kit, RockScatter.OUTCROP_SMALL)
	if not regions.is_empty():
		var large: int = regions.size()
		regions.append_array(small)
		_texture = art.kit_texture()
		var size: Vector2 = Vector2(TerrainKitDef.TILE) * KIT_SCALE
		for place: Vector3i in RockScatter.places(
			terrain, cols, rows, rock, symmetry, large, small.size()
		):
			var at: Vector2 = (
				IsoProjection.ground_to_px(place.x, place.y) - IsoProjection.TILE_LAYER_OFFSET
			)
			_rects.append(Rect2(at - size * 0.5, size))
			_regions.append(Rect2(regions[place.z]))
	queue_redraw()


## The page regions of the kit's `rock/<kind>/<mask>` pieces, in the kit's mask order.
static func _regions_of(art: GroundAtlas, kit: TerrainKitDef, kind: StringName) -> Array[Rect2i]:
	var regions: Array[Rect2i] = []
	if art == null or kit == null:
		return regions
	for mask: String in kit.masks.get(kind, PackedStringArray()):
		if kit.has_piece(RockScatter.ROCK, kind, mask):
			var region: Rect2i = art.kit_region(TerrainKitDef.key(RockScatter.ROCK, kind, mask))
			if region.size != Vector2i.ZERO:
				regions.append(region)
	return regions


## How many outcrops the layer draws (tests).
func count() -> int:
	return _rects.size()


func _draw() -> void:
	if _texture == null:
		return
	for at: int in _rects.size():
		draw_texture_rect_region(_texture, _rects[at], _regions[at])
