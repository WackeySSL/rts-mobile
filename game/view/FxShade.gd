class_name FxShade
extends RefCounted
## The twin of `fx_uber.gdshader` (ADR 0059 section 2, plan row P770), as `TeamRecolour` is of the
## recolour shader: the shader is what ships and runs on the GPU, this is its reference for the
## tests and for tests/render/render_fx_passthrough.gd. Change one and the other in the same PR.
## Every function answers the premultiplied colour the shader writes (alpha 0 adds, alpha above 0
## mixes). View code only: it holds floats, and nothing in `game/sim` reads it.

## The vertex-colour modes (`r` byte = mode * MODE_STEP). NONE draws nothing.
enum Mode { NONE, SPRITE, SPRITE_ADD, PROBE }
const MODE_STEP: int = 32
const PROBE_BIAS: float = 0.0009765625  ## A quarter-texel-safe nudge, 1 / 1024 (as the shader).
const PROBE_SCALE: float = 4.0
const PROBE_SCROLL: float = 0.001  ## Noise tiles a ms of match time scrolls the probe.


## The vertex colour of a quad: mode, age 0..1, seed 0..255 and alpha 0..1, in 8 bits each.
static func encode(mode: int, age: float, seed_byte: int, alpha: float) -> Color:
	return Color8(
		mode * MODE_STEP, roundi(age * 255.0), clampi(seed_byte, 0, 255), roundi(alpha * 255.0)
	)


## The mode a vertex colour carries.
static func mode_of(code: Color) -> int:
	return (code.r8 + MODE_STEP / 2) / MODE_STEP


## The passthrough: `COLOR` (texture times modulate) premultiplied, nothing else.
static func passthrough(color: Color) -> Color:
	return Color(color.r * color.a, color.g * color.a, color.b * color.a, color.a)


## The coded branch for one pixel. `tex` is the texture's texel, `uv` the pixel's UV (0..1 over
## the quad) and `now_ms` match time; the noise is FxNoise's.
static func shade(code: Color, tex: Color, uv: Vector2, now_ms: float) -> Color:
	var alpha: float = float(code.a8) / 255.0
	match mode_of(code):
		Mode.SPRITE:
			return _sprite(tex, alpha, tex.a * alpha)
		Mode.SPRITE_ADD:
			return _sprite(tex, alpha, 0.0)
		Mode.PROBE:
			var v: float = probe(code, uv, now_ms) * alpha
			return Color(v, v, v, 0.0)
	return Color(0.0, 0.0, 0.0, 0.0)


## The probe's noise value (0 to 1): one noise texel per pixel, no filtering.
static func probe(code: Color, uv: Vector2, now_ms: float) -> float:
	var age: float = float(code.g8) / 255.0
	var seed_byte: float = float(code.b8)
	var px: float = uv.x * PROBE_SCALE + seed_byte / 256.0 + PROBE_BIAS + age
	var py: float = uv.y * PROBE_SCALE - now_ms * PROBE_SCROLL
	return FxNoise.texel(floori(px * FxNoise.SIDE), floori(py * FxNoise.SIDE))


static func _sprite(tex: Color, alpha: float, out_alpha: float) -> Color:
	var weight: float = tex.a * alpha
	return Color(tex.r * weight, tex.g * weight, tex.b * weight, out_alpha)
