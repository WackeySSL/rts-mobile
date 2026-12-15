class_name FxNoise
extends RefCounted
## The noise texture of the FX uber material (ADR 0059 section 2, plan row P770): 128 x 128 white
## noise in one 8-bit channel, one value per texel from `LifeClock.mix` of the texel's index. The
## shader samples it with linear filtering and repeat, which turns it into value noise. Integer
## hash only: the same bytes on every device and in every run, and no `randi`, `randf` or
## `RandomNumberGenerator` (test_fx_uber.gd scans for them). View code only.

const SIDE: int = 128
## Salt of `LifeClock.mix` for the texels: far from RigLife's, AirFx's and the dust's.
const SALT: int = 0x6F000000

static var _image: Image = null
static var _bytes: PackedByteArray = PackedByteArray()
static var _texture: ImageTexture = null


## The noise image (L8, SIDE x SIDE), made once per app run.
static func image() -> Image:
	if _image == null:
		_bytes.resize(SIDE * SIDE)
		for index: int in SIDE * SIDE:
			_bytes[index] = (LifeClock.mix(index, SALT) >> 7) & 0xFF
		_image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_L8, _bytes)
	return _image


## The texture of `image`, made once per app run (needs no renderer to exist; a dummy one is fine).
static func texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(image())
	return _texture


## The value (0 to 1) of texel `x`, `y`, wrapped: what the shader's nearest probe reads.
static func texel(x: int, y: int) -> float:
	image()
	return float(_bytes[posmod(y, SIDE) * SIDE + posmod(x, SIDE)]) / 255.0


## The value at (`x`, `y`) in noise tiles (1 = `SIDE` texels): the bilinear sample the shader's
## linear, repeating `texture(noise, p)` takes, which turns the white noise into value noise.
static func value(x: float, y: float) -> float:
	var fx: float = x * SIDE - 0.5
	var fy: float = y * SIDE - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = fx - x0
	var top: float = lerpf(texel(x0, y0), texel(x0 + 1, y0), tx)
	var low: float = lerpf(texel(x0, y0 + 1), texel(x0 + 1, y0 + 1), tx)
	return lerpf(top, low, fy - y0)


## `value` with a smoothstep fade between the texels (P773, the shader's `smooth_value`): the same
## four texels, but no crease at the texel lines.
static func smooth_value(x: float, y: float) -> float:
	var fx: float = x * SIDE - 0.5
	var fy: float = y * SIDE - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = _fade(fx - x0)
	var top: float = lerpf(texel(x0, y0), texel(x0 + 1, y0), tx)
	var low: float = lerpf(texel(x0, y0 + 1), texel(x0 + 1, y0 + 1), tx)
	return lerpf(top, low, _fade(fy - y0))


## The smoothstep fade 3t^2 - 2t^3: 0 and 1 at the ends, flat at both.
static func _fade(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
