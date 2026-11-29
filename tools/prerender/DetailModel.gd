class_name DetailModel
extends Resource
## The 3D detail of one art id, `assets/art/models/<faction>/<id>_detail.tres` (ADR 0053 section
## 5): materials and parts, plus a seed for the variation of repeated parts. Data only; the
## builder (`BakeMesh`, `BakeShapes`) is code. The footprint, anchors and cuts stay in the id's
## `ArtModel` and `IsoSheetDef`.

@export var art_id: StringName = &""
@export var faction: StringName = &""
## A building's `ArtModel` (res path): its primitives are the body the parts lie on, and its poses
## are the damage stages (`BakeBuilding`). Empty for a unit or a terrain piece.
@export var art_model: String = ""
## A building's: the pose groups its `dmg2` chars beyond the `ArtModel`'s own `char` moves, the
## primitives and the detail parts alike. The 3D patch shows more of a team face than the SVG did,
## so KRITISK (ADR 0029 section 5: 20 to 50 % of the intact key coverage) may need more charred.
@export var kritisk_char: PackedStringArray = PackedStringArray()
@export var variation_seed: int = 0
@export var materials: Array[DetailMaterial] = []
@export var parts: Array[DetailPart] = []


## A value in [0, 1) that depends only on the three integers: an integer hash, no random stream,
## so a bake gives the same model every time.
static func hash01(seed_value: int, a: int, b: int) -> float:
	var h: int = (seed_value * 73856093) ^ (a * 19349663) ^ (b * 83492791)
	h = ((h >> 15) ^ h) * 0x2C1B3C6D & 0x7FFFFFFF
	h = ((h >> 12) ^ h) * 0x297A2D39 & 0x7FFFFFFF
	return float((h >> 8) ^ (h & 0xFFFFFF)) / 16777216.0


## The model in `path`, or null (with an error) when it is not a `DetailModel`.
static func read(path: String) -> DetailModel:
	var found: DetailModel = load(path) as DetailModel
	if found == null:
		push_error("%s is not a DetailModel" % path)
	return found


## The sheet parts the model has pieces for, in file order.
func part_names() -> Array[StringName]:
	var found: Array[StringName] = []
	for piece: DetailPart in parts:
		if piece.part not in found:
			found.append(piece.part)
	return found


func material_named(name: StringName) -> DetailMaterial:
	for found: DetailMaterial in materials:
		if found.id == name:
			return found
	return null


## What is wrong with the data, one line each; empty when it is sound.
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for index: int in parts.size():
		var piece: DetailPart = parts[index]
		if piece.shape not in DetailPart.SHAPES:
			found.append("%s part %d: unknown shape %s" % [art_id, index, piece.shape])
		if material_named(piece.material) == null:
			found.append("%s part %d: unknown material %s" % [art_id, index, piece.material])
		if piece.count < 1:
			found.append("%s part %d: count under 1" % [art_id, index])
		if piece.jitter < 0.0 or piece.jitter > 1.0:
			found.append("%s part %d: jitter %s outside 0 to 1" % [art_id, index, piece.jitter])
	if art_model != "":
		found.append_array(_art_problems())
	return found


## A building's: its `ArtModel` loads, and every material its primitives use, and `CHAR`, is one
## of the model's materials.
func _art_problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var art: ArtModel = load(art_model) as ArtModel if ResourceLoader.exists(art_model) else null
	if art == null:
		return PackedStringArray(["%s: art_model %s is not an ArtModel" % [art_id, art_model]])
	var names: Array[StringName] = [BakeBuilding.CHAR]
	for prim: ArtPrim in art.primitives(&"hull") + art.damage_prims(2):
		if prim.material not in names:
			names.append(prim.material)
	for name: StringName in names:
		if material_named(name) == null:
			found.append("%s: no material %s for its ArtModel" % [art_id, name])
	return found


## Builds the pieces of sheet part `part` into `m`, leaving out those that reach less than `min_top`
## tiles high (the terrain kit's shadow skips the flat ground). `material_of`, when given, maps a
## piece to the material it is built in, &"" to leave it out (a building's damage pose).
func build(
	part: StringName, m: BakeMesh, min_top: float = -1.0, material_of: Callable = Callable()
) -> void:
	for index: int in parts.size():
		var piece: DetailPart = parts[index]
		if piece.part != part or piece.top() < min_top:
			continue
		var mat: StringName = material_of.call(piece) if material_of.is_valid() else piece.material
		if mat == &"":
			continue
		for side: int in 2 if piece.mirror else 1:
			for copy: int in piece.count:
				var h: float = hash01(variation_seed, index, copy * 2 + side)
				var shift: Vector3 = piece.step * (float(copy) + piece.jitter * (h - 0.5))
				m.offset = shift * Vector3(1.0, -1.0 if side == 1 else 1.0, 1.0)
				piece.emit(m, side == 1, mat)
	m.offset = Vector3.ZERO
