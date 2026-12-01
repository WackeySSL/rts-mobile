class_name FxUvCell
extends RefCounted
## The region-local UV cell of the effects page (P771, ADR 0059 section 2): `SIDE` square texels,
## texel (i, j) = (i, j) / (SIDE - 1) in red and green (8 bits, rounded). A coded procedural quad
## draws it inset by half a texel (`inset`), so the linear filter reads 0..1 across the quad
## whatever page the quad sits on (`UV` of a canvas shader is page space). Kept apart from FxPage,
## which pulls in every layer, so `FxShade` and the render test need only this. View code only.

const SIDE: int = 64


## The 8-bit value of texel `index`, 0 to 255.
static func byte_of(index: int) -> int:
	return roundi(255.0 * index / (SIDE - 1))


## The cell's image (RGBA8, blue 0, alpha 255).
static func image() -> Image:
	var made: Image = Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y: int in SIDE:
		for x: int in SIDE:
			made.set_pixel(x, y, Color8(byte_of(x), byte_of(y), 0, 255))
	return made


## `cell` (the cell's region on its texture) inset by half a texel on every side.
static func inset(cell: Rect2) -> Rect2:
	return cell.grow(-0.5)
