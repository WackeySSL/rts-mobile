class_name DetailPart
extends Resource
## One piece of a `_detail.tres` model: a shape, where it is and what it is made of. Coordinates
## are the model's grid frame, tiles (x forward, y right-down, z up), as `ArtModel` has them.
## Shapes and the fields each reads:
##   box      `a` centre, `size`
##   bar      `a` to `b`, `size.y` across, `size.z` tall
##   cylinder `a` to `b`, `radius`, `radius2` (a cone when 0 or more), `segs`, `bevel` (chamfer)
##   dome     `a` centre, `b` the way it faces, `radius`, `segs`, `radius2` its height over its
##            radius when above 0 (a stone; else the shallow default)
##   torus    `a` centre, `b` the axis, `radius` (ring), `radius2` (tube), `segs`, `sides`
##   solid    `planes` (nx, ny, nz, d) outward, `bevel`
##   cliff    a wall face: `a` to `b` the foot, `size.z` tall, `radius` the groove depth,
##            `radius2` the noise seed (see `BakeShapes.cliff`);
##            `size.y` above 0 is the height at `b`, below 0 a point there (height 0), `size.x`
##            above 0 turns the face inward; `size.z`, the height at `a`, must be above 0
##   slope    a sloped quad: `a` centre, `b.x` and `b.y` the way up, `b.z` the climb per tile,
##            `size.x` and `size.y` across (see `BakeShapes.slope`)
##   cone     a corner ramp's cone surface: `a` the apex (x, y, tile-local), `b.x`, `b.y` the climb
##            (each -1 or 1), `b.z` the depth in tiles, `size.z` the rise, `radius` the tone level
##            to emit of `radius2` levels, `segs` the quads per tile side (see `BakeShapes.cone`)
##   tongue   the top piece's lip over a face: `a` to `b` the front edge at the top's height,
##            `radius2` the seed (the face's; see `BakeShapes.tongue`)
##   trim     `a` to `b` on a raised top's back edge, `size.z` the most it reaches past the edge,
##            tiles, `radius` and `size.x` its reach at `a` and at `b` (shares; a ragged bump
##            between when equal, a ramp when not), `radius2` the seed: flat, at the top's height
##   quad     `a` centre, `size.x` and `size.y` across: one flat face facing up, no sides (ground)
## `group` ties a building's part to its `ArtModel` pose group, so a damage stage that hides, moves
## or chars the group does the same to the part (`BakeBuilding`). `mirror` adds the copy across
## y = 0; `count` repeats along `step`, each copy moved by up to `jitter` of a step from the model's
## variation seed.

const SHAPES: Array[StringName] = [
	&"box",
	&"bar",
	&"cylinder",
	&"dome",
	&"torus",
	&"solid",
	&"quad",
	&"cliff",
	&"trim",
	&"tongue",
	&"slope",
	&"cone"
]

@export var part: StringName = &"hull"  ## The sheet part it belongs to: hull, turret or head.
@export var shape: StringName = &"box"
@export var material: StringName = &""
@export var group: StringName = &""
@export var a: Vector3 = Vector3.ZERO
@export var b: Vector3 = Vector3.ZERO
@export var size: Vector3 = Vector3.ONE
@export var radius: float = 0.1
@export var radius2: float = -1.0
@export var segs: int = 16
@export var sides: int = 6
@export var bevel: float = BakeMesh.BEVEL
@export var planes: PackedVector4Array = PackedVector4Array()
@export var mirror: bool = false
@export var count: int = 1
@export var step: Vector3 = Vector3.ZERO
@export_range(0.0, 1.0) var jitter: float = 0.0


## The highest z the piece reaches, tiles, so a shadow can skip what lies flat on the ground. With
## `count` above 1 it is the highest copy's (`step.z` per copy, plus the most `jitter` moves one:
## half a step either way). `DetailModel.problems` refuses a `count` under 1 and a `jitter` outside
## 0 to 1, so every term is at least 0.
func top() -> float:
	var copies: float = maxf(step.z, 0.0) * float(count - 1) + absf(step.z * jitter) * 0.5
	return _top_one() + copies


## The top of one copy at `a`.
func _top_one() -> float:
	if shape == &"cone":  # the cone's height is its rise over the tile floor; `a.z` is not used
		return size.z
	var above: float = 1.0
	if shape == &"cliff":  # the crest runs from a.z + size.z to b.z + the height at b
		var at_b: float = size.z if size.y == 0.0 else maxf(size.y, 0.0)
		return maxf(a.z + size.z, b.z + at_b)
	match shape:
		&"quad":
			above = 0.0
		&"box":
			above = size.z * 0.5
		&"bar":  # the box's corners: each half extent times its axis's share of z
			if a.distance_to(b) < 1e-6:
				return a.z + size.z * 0.5
			var frame: Basis = BakeShapes.bar_basis(a, b)
			var half: Vector3 = Vector3(a.distance_to(b), size.y, size.z) * 0.5
			return (
				(a.z + b.z) * 0.5
				+ absf(frame.x.z) * half.x
				+ absf(frame.y.z) * half.y
				+ absf(frame.z.z) * half.z
			)
		&"cylinder":  # an end disc rises its radius times the axis's lean from the vertical
			var length: float = a.distance_to(b)
			var lean: float = (
				0.0 if length < 1e-6 else sqrt(maxf(1.0 - pow((b.z - a.z) / length, 2), 0.0))
			)
			var end_r: float = radius2 if radius2 >= 0.0 else radius
			return maxf(a.z + radius * lean, b.z + end_r * lean)
		&"dome":  # the apex along the facing, or the base disc's rim when it leans
			var facing: Vector3 = b.normalized()
			var rise: float = radius2 if radius2 > 0.0 else BakeShapes.DOME_RISE
			var rim: float = radius * sqrt(maxf(1.0 - facing.z * facing.z, 0.0))
			above = maxf(facing.z * radius * rise, rim)
		&"torus":  # the ring rises its radius times the axis's lean, the tube its own radius
			var axis: Vector3 = b.normalized()
			above = radius * sqrt(maxf(1.0 - axis.z * axis.z, 0.0)) + radius2
		&"slope":
			above = maxf(b.z, 0.0) * 0.5
		&"cone":
			above = size.z
		&"tongue", &"trim":
			above = 0.0
	return a.z + above


## Adds the piece to `m`; `flip` is the mirrored copy, `mat` the material when not its own.
func emit(m: BakeMesh, flip: bool, mat: StringName = &"") -> void:
	var s: Vector3 = Vector3(1.0, -1.0 if flip else 1.0, 1.0)
	var used: StringName = mat if mat != &"" else material
	match shape:
		&"box":
			BakeShapes.box(m, used, a * s, size, bevel)
		&"bar":
			BakeShapes.bar(m, used, a * s, b * s, size.y, size.z, bevel)
		&"cylinder":
			BakeShapes.cylinder(m, used, a * s, b * s, radius, segs, bevel, radius2)
		&"dome":
			BakeShapes.dome(
				m,
				used,
				a * s,
				b * s,
				radius,
				segs,
				radius2 if radius2 > 0.0 else BakeShapes.DOME_RISE
			)
		&"torus":
			BakeShapes.torus(m, used, a * s, b * s, radius, radius2, segs, sides)
		&"quad":
			BakeShapes.quad(m, used, a * s, Vector2(size.x, size.y))
		&"cliff":
			BakeShapes.cliff(
				m,
				used,
				a * s,
				b * s,
				size.z,
				radius,
				int(radius2),
				-1.0 if size.y == 0.0 else maxf(size.y, 0.0),
				size.x > 0.0
			)
		&"slope":
			BakeShapes.slope(m, used, a * s, Vector2(b.x, b.y * s.y), b.z, Vector2(size.x, size.y))
		&"cone":
			BakeShapes.cone(
				m,
				used,
				Vector2(a.x, a.y * s.y),
				Vector2(b.x, b.y * s.y),
				b.z,
				size.z,
				int(radius),
				int(radius2),
				segs
			)
		&"tongue":
			BakeShapes.tongue(m, used, a * s, b * s, int(radius2))
		&"trim":
			BakeShapes.trim(m, used, a * s, b * s, size.z, radius, size.x, int(radius2))
		&"solid":
			var found: Array[Plane] = []
			for v: Vector4 in planes:
				found.append(Plane(Vector3(v.x, v.y, v.z) * s, v.w))
			m.solid(used, found, bevel)
