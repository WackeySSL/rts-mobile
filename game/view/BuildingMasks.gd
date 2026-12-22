class_name BuildingMasks
extends RefCounted
## Where a building's picture really is (row 269): the opaque texels of a frame, one BitMap per
## frame, read from its PNG the first time a tap asks for it and kept. The atlas keeps no CPU copy
## of its page, and reading one back would stall the GPU. Only the `Picker` asks, through
## `PickSnapshot.building_picture`, and only where a building stands in front of a gun, so most
## matches read none or a few.

const OPAQUE: float = 0.5  ## The alpha from which a texel is picture.

var _masks: Dictionary[String, BitMap] = {}  ## By path; null for a frame that cannot be read.


## Whether frame `frame` of `part` of `sheet` covers the point `at`, world px at zoom 1 from the
## footprint's centre. A frame that cannot be read counts as its whole canvas.
func covers(sheet: IsoSheetDef, part: StringName, frame: int, at: Vector2) -> bool:
	var canvas: Vector2 = sheet.frame_size(part)
	var px: Vector2 = at / WorldSort.ART_SCALE + Vector2(sheet.origin(part))
	if not Rect2(Vector2.ZERO, canvas).has_point(px):
		return false
	var path: String = sheet.path(part, BuildingLayer.NO_FRAME, frame)
	if not _masks.has(path):
		_masks[path] = _read(path) if sheet.png else null
	var mask: BitMap = _masks[path]
	# A damage patch's PNG is smaller than its canvas (`IsoAtlas.DAMAGE_SCALE`).
	return mask == null or mask.get_bitv(Vector2i(px * Vector2(mask.get_size()) / canvas))


static func _read(path: String) -> BitMap:
	var image: Image = IsoAtlas.read_png(path)
	if image == null:
		return null
	var mask: BitMap = BitMap.new()
	mask.create_from_image_alpha(image, OPAQUE)
	return mask
