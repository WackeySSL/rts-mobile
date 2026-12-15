class_name FxShade
extends RefCounted
## The twin of `fx_uber.gdshader` (ADR 0059 section 2, plan row P770), as `TeamRecolour` is of the
## recolour shader: the shader is what ships and runs on the GPU, this is its reference for the
## tests and for tests/render/render_fx_passthrough.gd. Change one and the other in the same PR.
## Every function answers the premultiplied colour the shader writes (alpha 0 adds, alpha above 0
## mixes). View code only: it holds floats, and nothing in `game/sim` reads it.

## The vertex-colour modes (`r` byte = mode * MODE_STEP). NONE draws nothing.
## FLAME and GLOW are P771's; a JET is a flame lying down (its base at u = 0); GLOW_TINT (P281) is
## the glow in a colour along the look's three `glow_tints` (the seed byte, 0 to 255, is the place).
## FIREBALL (P773) is a blast's swelling ball, cooled white to red by age; its `r` byte is 255, the
## top of the byte (8 * MODE_STEP would not fit), which `mode_of` still reads as 8.
enum Mode { NONE, SPRITE, SPRITE_ADD, PROBE, FLAME, GLOW, JET, GLOW_TINT, FIREBALL }
const MODE_STEP: int = 32
## The shader's `glow_tint0..2` defaults, for a look with fewer than three `glow_tints`.
const TINT_DEFAULTS: Array[Vector3] = [
	Vector3(1.0, 0.72, 0.3), Vector3(0.35, 0.95, 0.72), Vector3(0.85, 0.93, 1.0)
]
const PROBE_BIAS: float = 0.0009765625  ## A quarter-texel-safe nudge, 1 / 1024 (as the shader).
## Noise tiles over the quad: 32 texels, so a texel is a pixel at 32 px.
const PROBE_SCALE: float = 0.25
const PROBE_SCROLL: float = 0.001  ## Noise tiles a ms of match time scrolls the probe.
## The flame's octaves in noise tiles per quad (3, 6, 12 and 24 texels) and where each starts.
const OCTAVES: Array[float] = [0.0234375, 0.046875, 0.09375, 0.1875]
const SHIFTS: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.37, 0.61), Vector2(0.74, 0.22), Vector2(0.11, 0.83)
]
## The turns (cos, sin) of the fireball's two octaves round the quad's middle (P773): apart, so
## their texel grids never line up into squares.
const FIREBALL_TURNS: Array[Vector2] = [Vector2(0.8, 0.6), Vector2(0.96, -0.28)]

## The flame's flow and flicker repeat every FLOW_MS of match time (a whole number of noise tiles).
const FLOW_MS: float = 320000.0

static var _default_look: LifeSettings = null


## The vertex colour of a quad: mode, age 0..1, seed 0..255 and alpha 0..1, in 8 bits each.
static func encode(mode: int, age: float, seed_byte: int, alpha: float) -> Color:
	return Color8(
		mini(mode * MODE_STEP, 255),
		roundi(age * 255.0),
		clampi(seed_byte, 0, 255),
		roundi(alpha * 255.0)
	)


## The mode a vertex colour carries.
static func mode_of(code: Color) -> int:
	return (code.r8 + MODE_STEP / 2) / MODE_STEP


## The passthrough: `COLOR` (texture times modulate) premultiplied, nothing else.
static func passthrough(color: Color) -> Color:
	return Color(color.r * color.a, color.g * color.a, color.b * color.a, color.a)


## The region-local UV the shader reads from FxPage's UV cell for a pixel at `uv` (0..1 over the
## quad): the cell's 8-bit texels (`FxUvCell.byte_of`) filtered linearly, so it is `uv` to within
## 1/510 (the rounding of a texel to a byte).
static func local_uv(uv: Vector2) -> Vector2:
	return Vector2(_cell(uv.x), _cell(uv.y))


## The coded branch for one pixel. `tex` is the texture's texel (the sprite modes), `uv` the pixel's
## UV (0..1 over the quad; the procedural modes take their local UV from it, `local_uv`), `now_ms`
## match time and `look` the ramp and flicker (LifeSettings' defaults when null); the noise is
## FxNoise's.
static func shade(
	code: Color, tex: Color, uv: Vector2, now_ms: float, look: LifeSettings = null
) -> Color:
	return shade_local(code, tex, local_uv(uv), now_ms, look)


## `shade` for a pixel whose local UV `luv` is given exactly (what the shader reads from the cell,
## after its filter).
static func shade_local(
	code: Color, tex: Color, luv: Vector2, now_ms: float, look: LifeSettings = null
) -> Color:
	var alpha: float = float(code.a8) / 255.0
	match mode_of(code):
		Mode.SPRITE:
			return _sprite(tex, alpha, tex.a * alpha)
		Mode.SPRITE_ADD:
			return _sprite(tex, alpha, 0.0)
		Mode.PROBE:
			var v: float = probe(code, luv, now_ms) * alpha
			return Color(v, v, v, 0.0)
		Mode.FLAME:
			return _added(flame(code, luv, now_ms, look), alpha)
		Mode.JET:
			return _added(flame(code, Vector2(luv.y, 1.0 - luv.x), now_ms, look), alpha)
		Mode.FIREBALL:
			return _added(fireball(code, luv, now_ms, look), alpha)
		Mode.GLOW:
			var look_of: LifeSettings = _look(look)
			var at: Vector2 = (luv - Vector2(0.5, 0.5)) * 2.0
			var g: float = clampf(1.0 - at.length(), 0.0, 1.0)
			return _added(_rgb(look_of.glow_color) * (g * g), alpha)
		Mode.GLOW_TINT:
			var tints: PackedColorArray = _look(look).glow_tints
			var at: Vector2 = (luv - Vector2(0.5, 0.5)) * 2.0
			var g: float = clampf(1.0 - at.length(), 0.0, 1.0)
			var s: float = float(code.b8) / 255.0 * 2.0
			var tint: Vector3 = _tint(tints, 0).lerp(_tint(tints, 1), clampf(s, 0.0, 1.0))
			tint = tint.lerp(_tint(tints, 2), clampf(s - 1.0, 0.0, 1.0))
			return _added(tint * (g * g), alpha)
	return Color(0.0, 0.0, 0.0, 0.0)


## The flame's premultiplied colour (rgb of the additive output, alpha not yet applied) at the
## local UV `luv`: a tapering body that sways and is bitten by four octaves of value noise, flowing
## up with match time and flickering from it, hot in its core; age cools it.
static func flame(code: Color, luv: Vector2, now_ms: float, look: LifeSettings = null) -> Vector3:
	var data: LifeSettings = _look(look)
	var age: float = float(code.g8) / 255.0
	var seed_byte: float = float(code.b8)
	var ms: float = fposmod(now_ms, FLOW_MS)
	var h: float = 1.0 - luv.y
	var x: float = luv.x * 2.0 - 1.0
	var o: Vector2 = Vector2(seed_byte / 256.0, seed_byte / 100.0)
	var n: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for k: int in 4:
		var flow: float = fposmod(ms * (0.0012 * OCTAVES[k]), 1.0)
		var at: Vector2 = luv * OCTAVES[k] + Vector2(0.0, flow) + o + SHIFTS[k]
		n[k] = FxNoise.value(at.x, at.y)
	var flick: float = FxNoise.value(seed_byte / 256.0, fposmod(ms * 0.0000625, 1.0)) - 0.5
	var sway: float = (n[0] * 0.6 + n[1] * 0.4 - 0.5) * 1.6 * h
	var r: float = lerpf(0.85, 0.15, h) * (1.0 + data.flame_flicker * flick * 2.0)
	var body: float = 1.0 - absf(x - sway) / r
	var bite: float = (n[2] * 0.6 + n[3] * 0.4 - 0.5) * (0.4 + h)
	var inten: float = clampf((body + bite - h * 0.35) * 5.6, 0.0, 1.0)
	inten *= clampf((1.0 - h) * 3.0, 0.0, 1.0)
	var heat: float = clampf(inten * (1.4 - 0.4 * h) - age * data.flame_cool, 0.0, 1.0)
	# The foot fades out bitten by the fine octave: no straight edge at the anchor.
	var foot: float = clampf(h * 10.0 - 0.8 + (n[3] - 0.5) * 2.0, 0.0, 1.0)
	return ramp(heat, data) * (minf(inten * 1.5, 1.0) * foot)


## The fireball's premultiplied colour (rgb, alpha not yet applied) at the local UV `luv` (P773): a
## round ball whose edge billows with two octaves of the rising smooth noise
## (`FxNoise.smooth_value`), hot in its core; age cools it by `fireball_cool` through the ramp,
## white-hot at birth and red near its end.
static func fireball(
	code: Color, luv: Vector2, now_ms: float, look: LifeSettings = null
) -> Vector3:
	var data: LifeSettings = _look(look)
	var age: float = float(code.g8) / 255.0
	var seed_byte: float = float(code.b8)
	var ms: float = fposmod(now_ms, FLOW_MS)
	var r: float = ((luv - Vector2(0.5, 0.5)) * 2.0).length()
	var o: Vector2 = Vector2(seed_byte / 256.0, seed_byte / 100.0)
	var n: Array[float] = [0.0, 0.0]
	for k: int in 2:
		var cs: Vector2 = FIREBALL_TURNS[k]
		var d: Vector2 = luv - Vector2(0.5, 0.5)
		var turned: Vector2 = Vector2(cs.x * d.x - cs.y * d.y, cs.y * d.x + cs.x * d.y)
		turned += Vector2(0.5, 0.5)
		var flow: float = fposmod(ms * (0.0012 * OCTAVES[k + 1]), 1.0)
		var at: Vector2 = turned * OCTAVES[k + 1] + Vector2(0.0, flow) + o + SHIFTS[k + 1]
		n[k] = FxNoise.smooth_value(at.x, at.y)
	var edge: float = 1.0 - r + (n[0] * 0.6 + n[1] * 0.4 - 0.5) * 0.6
	# The billow stays inside the quad: nothing reaches its sides (r = 1 at their midpoints).
	var inten: float = clampf(edge * 2.0, 0.0, 1.0) * clampf((1.0 - r) * 8.0, 0.0, 1.0)
	var core: float = clampf(1.0 - r * 1.2 + (n[1] - 0.5) * 0.4, 0.0, 1.0)
	var heat: float = clampf(core * 1.2 + 0.15 - age * data.fireball_cool, 0.0, 1.0)
	return ramp(heat, data) * inten


## The blackbody ramp at `heat` (0 cold to 1 hot): `look`'s five stops, linear between them.
static func ramp(heat: float, look: LifeSettings = null) -> Vector3:
	var stops: PackedColorArray = _look(look).flame_ramp
	var s: float = heat * 4.0
	var c: Vector3 = _rgb(stops[0]).lerp(_rgb(stops[1]), clampf(s, 0.0, 1.0))
	c = c.lerp(_rgb(stops[2]), clampf(s - 1.0, 0.0, 1.0))
	c = c.lerp(_rgb(stops[3]), clampf(s - 2.0, 0.0, 1.0))
	return c.lerp(_rgb(stops[4]), clampf(s - 3.0, 0.0, 1.0))


## The probe's noise value (0 to 1): one noise texel per pixel, no filtering.
static func probe(code: Color, uv: Vector2, now_ms: float) -> float:
	var age: float = float(code.g8) / 255.0
	var seed_byte: float = float(code.b8)
	var px: float = uv.x * PROBE_SCALE + seed_byte / 256.0 + PROBE_BIAS + age
	var py: float = uv.y * PROBE_SCALE - now_ms * PROBE_SCROLL
	return FxNoise.texel(floori(px * FxNoise.SIDE), floori(py * FxNoise.SIDE))


static func _look(look: LifeSettings) -> LifeSettings:
	if look != null:
		return look
	if _default_look == null:
		_default_look = LifeSettings.new()
	return _default_look


## Stop `end` of `tints`, or the shader's default when the look has fewer (`FxUber.set_look` sets
## only the stops there are, at most three).
static func _tint(tints: PackedColorArray, end: int) -> Vector3:
	return _rgb(tints[end]) if end < tints.size() else TINT_DEFAULTS[end]


static func _rgb(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## An added colour: alpha 0 under premultiplied blending.
static func _added(rgb: Vector3, alpha: float) -> Color:
	return Color(rgb.x * alpha, rgb.y * alpha, rgb.z * alpha, 0.0)


## One axis of the UV cell: linear between the byte texels `FxUvCell.byte_of`.
static func _cell(u: float) -> float:
	var s: float = clampf(u, 0.0, 1.0) * (FxUvCell.SIDE - 1)
	var i: int = mini(floori(s), FxUvCell.SIDE - 2)
	var a: float = float(FxUvCell.byte_of(i)) / 255.0
	var b: float = float(FxUvCell.byte_of(i + 1)) / 255.0
	return lerpf(a, b, s - i)


static func _sprite(tex: Color, alpha: float, out_alpha: float) -> Color:
	var weight: float = tex.a * alpha
	return Color(tex.r * weight, tex.g * weight, tex.b * weight, out_alpha)
