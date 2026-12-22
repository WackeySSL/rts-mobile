class_name BuildingMasks
extends RefCounted
## Where a building's picture really is (row 269): the opaque texels of the intact body frame, one
## BitMap per art id, read from the frame's PNG the first time a tap asks for it and kept. The atlas
## keeps no CPU copy of its page, and reading one back would stall the GPU. Only the `Picker` asks,
## through `PickSnapshot.building_picture`, and only where a building stands in front of a gun, so
## most matches read none or a few. The moving element, a door and the damage are left out.

const OPAQUE: float = 0.5  ## The alpha from which a texel is picture.

var _masks: Dictionary[StringName, BitMap] = {}  ## Null for a sheet whose frame cannot be read.


## Whether the body of `sheet` covers the point `at`, world px at zoom 1 from the footprint's
## centre. True for no sheet and for a frame that cannot be read: the whole shape counts then.
func covers(sheet: IsoSheetDef, at: Vector2) -> bool:
	if sheet == null:
		return true
	if not _masks.has(sheet.art_id):
		_masks[sheet.art_id] = _read(sheet)
	var mask: BitMap = _masks[sheet.art_id]
	if mask == null:
		return true
	var origin: Vector2i = sheet.origin(BuildingLayer.BODY)
	var texel: Vector2i = Vector2i((at / WorldSort.ART_SCALE + Vector2(origin)).floor())
	return Rect2i(Vector2i.ZERO, mask.get_size()).has_point(texel) and mask.get_bitv(texel)


static func _read(sheet: IsoSheetDef) -> BitMap:
	if not sheet.png:
		return null
	var image: Image = IsoAtlas.read_png(sheet.path(BuildingLayer.BODY, BuildingLayer.NO_FRAME))
	if image == null:
		return null
	var mask: BitMap = BitMap.new()
	mask.create_from_image_alpha(image, OPAQUE)
	return mask
