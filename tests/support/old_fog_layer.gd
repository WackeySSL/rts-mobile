extends FogLayer
## The reference of `test_fog_paint_same_picture.gd` (row 211): `FogLayer` with `_paint` as it was
## before the patch wrote and handed on only the tiles whose alpha changed: every listed cell
## written and handed on, and always "changed", so every update uploads. Not a suite.


func _paint(
	fog: FogGrid, player: int, shade: int, cells: PackedInt32Array, _all: bool = false
) -> int:
	var base: int = (player - 1) * fog.cells
	var counts: PackedInt32Array = fog.visible
	var seen: PackedByteArray = fog.explored
	var bytes: PackedByteArray = _goal if _fading else _bytes
	for cell: int in cells:
		var alpha: int = UNEXPLORED_ALPHA
		if seen[base + cell] != 0:
			alpha = shade
		if counts[base + cell] > 0:
			alpha = VISIBLE_ALPHA
		bytes[cell * BYTES_PER_TEXEL + ALPHA_BYTE] = alpha
	painted.emit(cells)
	return cells.size() + 1
