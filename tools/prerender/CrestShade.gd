extends RefCounted
## A plateau's back-crest shadow and drop line, texel by texel (P688d round 2; row 254): pure and
## static, so `bake_kit.gd` paints with it and a test pins it. The canvas point (u, v) is in tiles
## from the top's apex (u: -1 left edge .. 1 right edge, v: 1 = one tile down the canvas).
##
## A band belongs to the cell by SCREEN COLUMN: the `ne` edge owns the right half of the canvas,
## the `nw` edge the left, so the sheared end of a band never leaves the canvas. The shadow (the
## ground in an earth tone, `bake_kit.gd`) has alpha `SHADOW_ALPHA` just beyond the edge, fading to
## none at `SHADOW_REACH` tiles by `(1 - d / reach) ^ SHADOW_POW`, capped at `SHADOW_MAX`, and
## faded out over the canvas's top `FADE` so it is never cut there. The drop line is `DROP` wide.
## `inner_n` tapers each half to nothing over `INNER`.
##
## Row 254 splits a crest in two pieces: the soft shadow alone (`shade`), which `WallLayer` draws
## with nearest filtering in one group under the sorted world, and the drop line under the lip
## (`drop`), drawn as before. Linear filtering of the long shadow blended each piece's apex column
## with its empty half: a light 1 px seam at every join.

const SHADOW_ALPHA: float = 1.0
const SHADOW_REACH: float = 0.56
const SHADOW_POW: float = 1.15
const SHADOW_MAX: float = 0.70
const DROP: float = 0.03
const INNER: float = 0.3
const FADE: float = 4.0 / 32.0  ## The top four texel rows fade the shadow out.
const EAST_MASKS: PackedStringArray = ["n", "ne", "inner_n"]
const WEST_MASKS: PackedStringArray = ["n", "nw", "inner_n"]


## The distance (tiles, in the grid) beyond the edge piece `mask` owns at (u, v), and its taper,
## as (d, taper); d <= 0 is on the top or off its half.
static func _beyond(mask: String, u: float, v: float) -> Vector2:
	var east: bool = u >= 0.0
	if not (mask in (EAST_MASKS if east else WEST_MASKS)):
		return Vector2(-1.0, 0.0)
	var gx: float = (u + v) * 0.5
	var gy: float = (v - u) * 0.5
	var taper: float = 1.0
	if mask == "inner_n":
		taper = clampf(1.0 - u / INNER, 0.0, 1.0) if east else clampf(1.0 + u / INNER, 0.0, 1.0)
	return Vector2(-0.5 - (gy if east else gx), taper)


## The shadow's alpha at (u, v) on a canvas `head` rows over the top: 0 on the drop line.
static func shade(mask: String, u: float, v: float, head: int) -> float:
	var at: Vector2 = _beyond(mask, u, v)
	if at.x < DROP or at.x >= SHADOW_REACH or at.y <= 0.0:
		return 0.0
	var alpha: float = minf(SHADOW_ALPHA * pow(1.0 - at.x / SHADOW_REACH, SHADOW_POW), SHADOW_MAX)
	return alpha * at.y * fade(v, head)


## The drop line's alpha at (u, v): the taper on the line, 0 elsewhere.
static func drop(mask: String, u: float, v: float) -> float:
	var at: Vector2 = _beyond(mask, u, v)
	return at.y if at.x > 0.0 and at.x < DROP else 0.0


## 1 inside the canvas, a ramp over its top `FADE` under an empty top row (the canvas's top is
## v = -(40 + head) / 32).
static func fade(v: float, head: int) -> float:
	return clampf((v + (39.0 + head) / 32.0) / FADE, 0.0, 1.0)
