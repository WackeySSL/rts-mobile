class_name FxShadowCell
extends RefCounted
## The soft ground shadow of the effects page (P885b): a round, black blob whose alpha falls from
## the middle to nothing at the rim, `SIDE` texels square, generated at runtime like `FxUvCell`.
## The projectile layer draws it squashed to a 2:1 ellipse under a shell or missile from the one
## page texture, so a shadow costs no texture and no draw call of its own. View code only.

const SIDE: int = 32
## How fast the alpha falls towards the rim: alpha = (1 - distance) ^ this.
const FALLOFF: float = 1.6


## The alpha (0 to 1) of texel (`x`, `y`): 1 at the middle, 0 at and past the rim.
static func alpha_of(x: int, y: int) -> float:
	var middle: float = 0.5 * (SIDE - 1)
	var distance: float = Vector2(x - middle, y - middle).length() / (0.5 * SIDE)
	return pow(clampf(1.0 - distance, 0.0, 1.0), FALLOFF)


## The cell's image: black, RGBA8, alpha by `alpha_of`.
static func image() -> Image:
	var made: Image = Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y: int in SIDE:
		for x: int in SIDE:
			made.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha_of(x, y)))
	return made
