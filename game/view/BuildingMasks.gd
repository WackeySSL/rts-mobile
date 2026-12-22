class_name BuildingMasks
extends RefCounted
## Where a building's picture really is (row 269): a coarse BitMap per frame of a building's body,
## moving element and damage patch, made in the atlas bake from the rasters it packs, so a tap reads
## no file and no texture. The `IsoAtlas` owns them, so they go with it when a match needs another
## atlas. The players' frames of one file share a mask. Only the `Picker` asks, through
## `PickSnapshot.building_picture`.

const PARTS: Array[StringName] = [&"hull", &"anim", &"dmg2"]
const OPAQUE: float = 0.5  ## The alpha from which a texel is picture.
const CELL: int = 4  ## Texels a side of a mask's cell: 2 world px at bake scale 1.

var _of_file: Dictionary[StringName, BitMap] = {}
var _of_index: Dictionary[int, BitMap] = {}  ## By the frame's index in the atlas's table.


## Makes the mask of the raster `image` of file `file`, once per file.
func read(file: StringName, image: Image) -> void:
	if image == null or _of_file.has(file):
		return
	var mask: BitMap = BitMap.new()
	mask.create_from_image_alpha(image, OPAQUE)
	mask.resize((Vector2i(image.get_size()) / CELL).max(Vector2i.ONE))
	_of_file[file] = mask


## Gives the frame at `index` of the atlas's table the mask of `file`, if one was made.
func put(index: int, file: StringName) -> void:
	if _of_file.has(file):
		_of_index[index] = _of_file[file]


## Whether the frame at table index `index` covers `texel`, texels in its region of `size`. A frame
## with no mask covers its whole region.
func covers(index: int, texel: Vector2, size: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(texel):
		return false
	var mask: BitMap = _of_index.get(index)
	return mask == null or mask.get_bitv(Vector2i(texel * Vector2(mask.get_size()) / size))


## What the masks hold, bytes of bits.
func bytes() -> int:
	var total: int = 0
	for mask: BitMap in _of_file.values():
		total += ceili(mask.get_size().x * mask.get_size().y / 8.0)
	return total
