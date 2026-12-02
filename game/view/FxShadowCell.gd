class_name FxShadowCell
extends RefCounted
## The soft ground shadow of the effects page (P885b): a round, black blob, solid in its core and
## easing to nothing at the rim, `SIDE` texels square, generated at runtime like `FxUvCell`.
## The projectile layer draws it squashed to a 2:1 ellipse under a shell or missile from the one
## page texture, so a shadow costs no texture and no draw call of its own. View code only.

const SIDE: int = 32
## The share of the radius that is solid black; from there the alpha eases to 0 at the rim.
const CORE: float = 0.4


## The alpha (0 to 1) of texel (`x`, `y`): 1 at the middle, 0 at and past the rim.
static func alpha_of(x: int, y: int) -> float:
	var middle: float = 0.5 * (SIDE - 1)
	var distance: float = Vector2(x - middle, y - middle).length() / (0.5 * SIDE)
	return 1.0 - smoothstep(CORE, 1.0, distance)


## The cell's image: black, RGBA8, alpha by `alpha_of`.
static func image() -> Image:
	var made: Image = Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y: int in SIDE:
		for x: int in SIDE:
			made.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha_of(x, y)))
	return made
