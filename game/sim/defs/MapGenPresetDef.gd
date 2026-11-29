class_name MapGenPresetDef
extends Resource
## One landscape type's numbers for the map generator (ADR 0055 section 12): sizes, symmetry, the
## noise and the cell-visit budget. Loaded by the caller and passed in; the generator holds no
## number of its own. P693b and P694 add the landform and feature fields.

## The landscape type's id, the catalog id it keeps (`kestrel_flats`, `map_2`, `map_3`), and its
## title for the menus.
@export var id: StringName = &""
@export var title: String = ""
## The map sizes in tiles (the map is square): small, medium, large.
@export var sizes: PackedInt32Array = PackedInt32Array([48, 56, 64])
## `MapRelief.SYM_HALF_TURN` (0) or `SYM_TRANSPOSE` (1).
@export_enum("half_turn", "transpose") var symmetry: int = 1
## Tiles between two lattice points of the value noise: the bigger, the broader the blobs.
@export var noise_step: int = 8
## The noise is 0..1000; a cell at or above this is a blob cell.
@export var threshold: int = 520
## Majority passes over the blob mask, before one opening and one closing.
@export var smooth_passes: int = 2
## The most cell visits one generation may make (ADR 0055 section 12: 3 M on 64 x 64, re-rolls
## included).
@export var visit_budget: int = 3000000


## One text per problem, empty when the preset is usable. Runs at load time (`# alloc-ok`).
func problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if id == &"":
		out.append("preset has no id")
	if sizes.is_empty():
		out.append("preset has no sizes")
	for size: int in sizes:
		if size < 8 or size > 128:
			out.append("size %d is outside 8..128" % size)  # alloc-ok
	if symmetry < 0 or symmetry > 1:
		out.append("symmetry is neither half_turn nor transpose")
	if noise_step < 2 or noise_step > 64:
		out.append("noise_step is outside 2..64")
	if threshold < 1 or threshold > 999:
		out.append("threshold is outside 1..999")
	if smooth_passes < 0 or smooth_passes > 8:
		out.append("smooth_passes is outside 0..8")
	if visit_budget < 1:
		out.append("visit_budget is below 1")
	return out
