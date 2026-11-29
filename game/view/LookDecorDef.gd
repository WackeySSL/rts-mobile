class_name LookDecorDef
extends Resource
## A map look's decoration (ADR 0053 section 7, plan row P656f): `assets/art/terrain/looks/<look>/
## decor.tres`. Data only, for the view: the sim never reads it, so no hash, digest or movement
## depends on it. Roads are decoration (ADR 0053 question 4): a road cell is ordinary ground in the
## sim, and units are no faster on it.

## The road cells: cell -> the road piece's mask, `<edge>_<edge>` (the kit's `road` masks: the two
## edges the road leaves the cell through). The piece's terrain is the cell's own, so a road on
## grass draws `grass/road/<mask>`; a cell whose terrain has no such piece keeps its base piece.
@export var roads: Dictionary[Vector2i, StringName] = {}


## The road mask on `at`, "" for none.
func road_at(at: Vector2i) -> StringName:
	return roads.get(at, &"")
