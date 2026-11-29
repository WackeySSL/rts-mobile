class_name ReliefField
extends RefCounted
## The relief a match's layers lift their objects by (ADR 0055 section 9, plan P687): the height
## layer of the snapshot, its ramp list and the per-cell ramp index, held together once per match
## (`WallLayer` makes it and hands it to `WorldSort.set_relief`). Empty (`flat`) on a map with no
## relief, where every lift is 0. A lookup is `Relief.lift_px` with the index, O(1) and free of
## allocation.

var height: PackedByteArray = PackedByteArray()
var cols: int = 0
var ramps: PackedInt32Array = PackedInt32Array()
var by_cell: PackedInt32Array = PackedInt32Array()


static func make(levels: PackedByteArray, map_cols: int, map_rows: int) -> ReliefField:
	var field: ReliefField = ReliefField.new()
	if map_cols <= 0 or levels.size() != map_cols * map_rows:
		return field
	field.height = levels
	field.cols = map_cols
	field.ramps = Relief.ramp_list(levels, map_cols, map_rows)
	field.by_cell = Relief.ramp_index(field.ramps, map_cols, map_rows)
	return field


## Whether nothing is lifted: no height layer was given.
func flat() -> bool:
	return cols <= 0


## The lift, px, of the ground point (`x`, `y`) in milli-tiles.
func lift_at(x: int, y: int) -> int:
	return Relief.lift_px(height, cols, ramps, x, y, by_cell) if cols > 0 else 0


## The lift at the point `alpha` of the way from (`x0`, `y0`) to (`x1`, `y1`), as a moving object
## is drawn between two ticks.
func lift_between(x0: int, y0: int, x1: int, y1: int, alpha: float) -> int:
	if cols <= 0:
		return 0
	return lift_at(x0 + int(float(x1 - x0) * alpha), y0 + int(float(y1 - y0) * alpha))
