class_name BakeShapes
extends RefCounted
## Primitives on top of `BakeMesh` (P655's, rewritten): oriented boxes and bars from planes, and
## the round ones, cylinder or cone, dome and torus. Round shapes carry smooth normals that point
## away from their axis, so a facet never shows as a flat patch.

const DOME_RISE: float = 0.55  ## A dome rises this share of its radius.
const CREST_MAX: float = 0.12  ## The deepest the plateau's lip hangs over a face, share of height.


## An oriented box: `xf` places its centre and axes, `size` is its extent along each axis.
static func box_t(
	m: BakeMesh, mat: StringName, xf: Transform3D, size: Vector3, bevel: float = BakeMesh.BEVEL
) -> void:
	var planes: Array[Plane] = []
	for axis: int in 3:
		for sign: int in [-1, 1]:
			var n: Vector3 = xf.basis[axis].normalized() * float(sign)
			planes.append(Plane(n, n.dot(xf.origin) + size[axis] * 0.5))
	m.solid(mat, planes, minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.3))


static func box(
	m: BakeMesh, mat: StringName, centre: Vector3, size: Vector3, bevel: float = BakeMesh.BEVEL
) -> void:
	box_t(m, mat, Transform3D(Basis.IDENTITY, centre), size, bevel)


## One flat face facing up at the height of `centre`, `size` across (x, y), with no sides and no
## bevel: the terrain kit's ground, which must not show an edge below the diamond.
static func quad(m: BakeMesh, mat: StringName, centre: Vector3, size: Vector2) -> void:
	var h: Vector3 = Vector3(size.x, size.y, 0.0) * 0.5
	var corners: PackedVector3Array = [
		centre + Vector3(-h.x, -h.y, 0.0),
		centre + Vector3(h.x, -h.y, 0.0),
		centre + Vector3(h.x, h.y, 0.0),
		centre + Vector3(-h.x, h.y, 0.0),
	]
	m.shell(mat, [corners], PackedVector3Array([Vector3.BACK]), 0.0)


## A long thin box from `a` to `b`: `w` across, `h` along z.
static func bar(
	m: BakeMesh, mat: StringName, a: Vector3, b: Vector3, w: float, h: float, bevel: float = 0.0
) -> void:
	box_t(
		m, mat, Transform3D(bar_basis(a, b), (a + b) * 0.5), Vector3(a.distance_to(b), w, h), bevel
	)


## A bar's frame: x along `a` to `b`, z as near the grid's up as x allows, y across.
static func bar_basis(a: Vector3, b: Vector3) -> Basis:
	var x: Vector3 = (b - a).normalized()
	var up: Vector3 = Vector3.BACK if absf(x.z) < 0.97 else Vector3.UP
	var z: Vector3 = (up - x * x.dot(up)).normalized()
	return Basis(x, z.cross(x), z)


## A cylinder from `a` to `b`, a cone when `radius2` is at least 0, with `chamfer` ring at both
## ends when it has caps.
static func cylinder(
	m: BakeMesh,
	mat: StringName,
	a: Vector3,
	b: Vector3,
	radius: float,
	segs: int = 16,
	chamfer: float = 0.0,
	radius2: float = -1.0,
	caps: bool = true
) -> void:
	var length: float = a.distance_to(b)
	if length < 1e-6:
		return
	var axis: Vector3 = (b - a) / length
	var end_r: float = radius2 if radius2 >= 0.0 else radius
	var ch: float = minf(chamfer, length * 0.4) if caps else 0.0
	# Each ring: centre, radius, the axial lean of its normal and its bevel flag.
	var rings: Array[Array] = [[a, radius, 0.0, 0.0], [b, end_r, 0.0, 0.0]]
	if ch > 0.0:
		rings = [
			[a, radius - ch, -1.0, 0.0],
			[a + axis * ch, radius, -0.5, 1.0],
			[b - axis * ch, end_r, 0.5, 1.0],
			[b, end_r - ch, 1.0, 0.0],
		]
	var slope: float = (radius - end_r) / length
	var frame: Array[Vector3] = _frame(axis)
	for s: int in segs:
		var d0: Vector3 = _around(frame, s, segs)
		var d1: Vector3 = _around(frame, s + 1, segs)
		for band: int in rings.size() - 1:
			var lean: bool = rings.size() == 2 or band == 1
			_quad(m, mat, rings[band], rings[band + 1], [d0, d1], axis, slope if lean else NAN)
		if caps:
			_cap(m, mat, rings[0], [d0, d1], -axis)
			_cap(m, mat, rings[rings.size() - 1], [d0, d1], axis)


## A shallow dome on the disc of `radius` at `centre`, facing `normal`. `rise` is its height over
## its radius (`DOME_RISE` by default): a taller one, a stone, is a sphere cap whose rim normal
## follows the sphere.
static func dome(
	m: BakeMesh,
	mat: StringName,
	centre: Vector3,
	normal: Vector3,
	radius: float,
	segs: int = 6,
	rise: float = DOME_RISE
) -> void:
	var n: Vector3 = normal.normalized()
	var frame: Array[Vector3] = _frame(n)
	var top: Vector3 = centre + n * radius * rise
	var lean: Vector2 = Vector2(0.8, 0.6)  # the rim normal's share along the disc and the axis
	if rise != DOME_RISE:
		lean = Vector2(2.0 * rise, 1.0 - rise * rise) / (1.0 + rise * rise)
	for s: int in segs:
		var d0: Vector3 = _around(frame, s, segs)
		var d1: Vector3 = _around(frame, s + 1, segs)
		var n0: Vector3 = (d0 * lean.x + n * lean.y).normalized()
		var n1: Vector3 = (d1 * lean.x + n * lean.y).normalized()
		m.tri(
			mat,
			[centre + d0 * radius, centre + d1 * radius, top],
			[n0, n1, n],
			PackedFloat32Array([0.6, 0.6, 1.0])
		)


## A ring of tube radius `small` round `axis`, its centre circle of radius `big`.
static func torus(
	m: BakeMesh,
	mat: StringName,
	centre: Vector3,
	axis: Vector3,
	big: float,
	small: float,
	segs: int = 14,
	sides: int = 6
) -> void:
	var ax: Vector3 = axis.normalized()
	var frame: Array[Vector3] = _frame(ax)
	var flat: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	for s: int in segs:
		var d: Array[Vector3] = [_around(frame, s, segs), _around(frame, s + 1, segs)]
		for q: int in sides:
			var corner: Array[Vector3] = []  # p00, p01, p10, p11 and their normals
			var normal: Array[Vector3] = []
			for i: int in 4:
				var a: float = TAU * float(q + i % 2) / sides
				var n: Vector3 = d[i / 2] * cos(a) + ax * sin(a)
				normal.append(n)
				corner.append(centre + d[i / 2] * big + n * small)
			m.tri(mat, [corner[0], corner[2], corner[3]], [normal[0], normal[2], normal[3]], flat)
			m.tri(mat, [corner[0], corner[3], corner[1]], [normal[0], normal[3], normal[1]], flat)


## Two unit vectors across `axis`.
static func _frame(axis: Vector3) -> Array[Vector3]:
	var hint: Vector3 = Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u: Vector3 = axis.cross(hint).normalized()
	return [u, axis.cross(u)]


static func _around(frame: Array[Vector3], step: int, steps: int) -> Vector3:
	var t: float = TAU * float(step) / steps
	return frame[0] * cos(t) + frame[1] * sin(t)


## The band between two rings over one segment; `slope` is NAN for a chamfer, which leans by its
## rings instead.
static func _quad(
	m: BakeMesh,
	mat: StringName,
	r0: Array,
	r1: Array,
	d: Array[Vector3],
	axis: Vector3,
	slope: float
) -> void:
	var p: Array[Vector3] = []
	var n: Array[Vector3] = []
	var e: Array[float] = []
	for i: int in 4:
		var ring: Array = r1 if i >= 2 else r0
		var dir: Vector3 = d[i % 2]
		p.append(ring[0] + dir * ring[1])
		n.append((dir + axis * (ring[2] if is_nan(slope) else slope)).normalized())
		e.append(ring[3])
	m.tri(mat, [p[0], p[1], p[3]], [n[0], n[1], n[3]], PackedFloat32Array([e[0], e[1], e[3]]))
	m.tri(mat, [p[0], p[3], p[2]], [n[0], n[3], n[2]], PackedFloat32Array([e[0], e[3], e[2]]))


static func _cap(
	m: BakeMesh, mat: StringName, ring: Array, d: Array[Vector3], normal: Vector3
) -> void:
	var flat: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	m.tri(
		mat,
		[ring[0], ring[0] + d[0] * ring[1], ring[0] + d[1] * ring[1]],
		[normal, normal, normal],
		flat
	)


## How far the plateau's lip hangs over the face along its foot, `u` of the way from `a` to `b`, as
## a share of the face's height: 0 at both ends (so that neighbours meet) and kept under `1 - u`
## (so the tongue's shear stays inside the tile), up to `CREST_MAX` between, ragged. The face's cap
## and the top piece's tongue both read it; on screen the lip line lies `64 x drop` texels below
## the crest.
static func crest_drop(noise: FastNoiseLite, u: float) -> float:
	var pin: float = smoothstep(0.0, 0.1, minf(u, 1.0 - u))
	var n: float = 0.8 * noise.get_noise_2d(u * 11.0, 2.2) + 0.5 * noise.get_noise_2d(u * 39.0, 8.8)
	return minf(pin * CREST_MAX * clampf(0.5 + 0.9 * n, 0.05, 1.0), 1.0 - u)


static func _noise(seed_value: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	return noise


## A wall face (P653's cliff method, one prism side): its foot runs from `a` to `b` on the ground,
## `height` tall, the face looking away from the tile centre. The surface is carved INWARD only,
## into columns of uneven width and depth with narrow dark crevices between (the carve depth is
## also the vertex's `edge` value, which the cliff shader darkens), a slow irregular strata ledge,
## and a flush cap under the crest that ends on the lip line of `crest_drop` (the top piece's
## tongue covers the cap). Both ends, the foot and the crest are pinned (no carving), so faces that
## meet at a tile edge or a corner match, whatever `seed_value` is. `amp` is the deepest crevice,
## tiles. `height_b` (0 or more) is the height at `b` when it differs from `height` at `a`, which
## must be above 0 (a ramp's side wall). `inward` turns the face to look at the tile centre instead
## of away from it (a cheek standing on the tile's edge, looking over the ramp): the whole face
## then stands `amp` in from the edge, so its crevices reach the edge plane and no vertex lies
## past it.
static func cliff(
	m: BakeMesh,
	mat: StringName,
	a: Vector3,
	b: Vector3,
	height: float,
	amp: float,
	seed_value: int,
	height_b: float = -1.0,
	inward: bool = false
) -> void:
	const NU_TILE: int = 64  ## Columns a tile of length; a shorter face (an arc's piece) fewer.
	const NV: int = 48
	if height <= 0.0:
		push_error("BakeShapes.cliff: the height at a must be above 0")
		return
	var along: Vector3 = Vector3(b.x - a.x, b.y - a.y, 0.0).normalized()  # horizontal, even on a slope
	var out: Vector3 = _away(Vector3(-along.y, along.x, 0.0), (a + b) * 0.5)
	out = -out if inward else out
	var set_in: Vector3 = out * amp if inward else Vector3.ZERO
	var noise: FastNoiseLite = _noise(seed_value)
	var length: float = Vector2(b.x - a.x, b.y - a.y).length()
	var nu: int = clampi(ceili(NU_TILE * length - 0.001), 8, NU_TILE)
	var face: Array[PackedVector3Array] = []
	var carve: Array[PackedFloat32Array] = []
	for i: int in nu + 1:
		var u: float = float(i) / nu
		var pin: float = smoothstep(0.0, 0.1, minf(u, 1.0 - u))
		var cap: float = 1.0 - crest_drop(noise, u)
		var uw: float = u + 0.08 * noise.get_noise_2d(u * 5.0, 3.3)
		var width: float = 0.6 + 0.4 * (0.5 + 0.5 * noise.get_noise_2d(u * 3.3, 7.7))
		var tall: float = height if height_b < 0.0 else lerpf(height, height_b, u)
		var column: PackedVector3Array = PackedVector3Array()
		var depths: PackedFloat32Array = PackedFloat32Array()
		for j: int in NV + 1:
			var v: float = float(j) / NV
			var flow: float = (
				0.5 * noise.get_noise_2d(uw * length * 5.0, v * 0.35)
				+ 0.35 * noise.get_noise_2d(uw * length * 13.0, v * 0.55 + 9.0)
				+ 0.15 * noise.get_noise_2d(uw * length * 30.0, v * 0.8 + 4.0)
			)
			var ledge: float = (
				0.5
				+ (
					0.5
					* sin(
						(
							v * (14.0 + 6.0 * noise.get_noise_2d(u * 4.0, 1.0))
							+ 5.0 * noise.get_noise_2d(u * 2.5, 6.6)
						)
					)
				)
			)
			var groove: float = clampf(
				smoothstep(-0.1, 0.35, flow) * width + 0.12 * ledge, 0.0, 1.0
			)
			var held: float = (
				pin * smoothstep(0.0, 0.15, v) * (1.0 - smoothstep(cap - 0.04, cap, v))
			)
			column.append(
				a.lerp(b, u) + set_in - out * (amp * groove * held) + Vector3(0.0, 0.0, v * tall)
			)
			depths.append(groove * held)
		face.append(column)
		carve.append(depths)
	for i: int in nu:
		for j: int in NV:
			var q: Array[Vector3] = [face[i][j], face[i + 1][j], face[i + 1][j + 1], face[i][j + 1]]
			var e: PackedFloat32Array = PackedFloat32Array(
				[carve[i][j], carve[i + 1][j], carve[i + 1][j + 1], carve[i][j + 1]]
			)
			_tris(m, mat, q, out, e)


## A sloped quad over the tile: `centre` is its middle (its z the height there), `rise` the climb
## per tile along the horizontal direction `up` (a unit vector), `size` across. The ramp's surface.
static func slope(
	m: BakeMesh, mat: StringName, centre: Vector3, up: Vector2, rise: float, size: Vector2
) -> void:
	var h: Vector2 = size * 0.5
	var corners: PackedVector3Array = PackedVector3Array()
	for at: Vector2 in [
		Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)
	]:
		corners.append(centre + Vector3(at.x, at.y, rise * at.dot(up)))
	var n: Vector3 = Vector3(-up.x * rise, -up.y * rise, 1.0).normalized()
	m.shell(mat, [corners], PackedVector3Array([n]), 0.0)


## The surface of a corner ramp's rounded cone over the tile (ADR 0055 R4, R5): the height there is
## `rise * (1 - r / depth)` (0 below), r the distance from `apex` (tile-local, a vertex of the
## corner square) counted only away from the plateau: along each axis the way `climb` points the
## distance is 0, so beside the cone the surface is an arm's own linear slope and the contours in
## the square are quarter circles round the apex. `n` x `n` quads over the tile and 0.01 past it
## (as `slope` overlaps), each flat-shaded in the tone `level` of `levels` (the tone follows the
## height, as the straight track's bands do); only the quads of that level are emitted, so one part
## is one tone. Heights at the vertices are the exact function, so every edge is continuous with
## the arm's plane; normals are the analytic gradient (smooth).
static func cone(
	m: BakeMesh,
	mat: StringName,
	apex: Vector2,
	climb: Vector2,
	depth: float,
	rise: float,
	level: int,
	levels: int,
	n: int
) -> void:
	var reach: float = 0.51
	var step: float = 2.0 * reach / n
	for j: int in n:
		for i: int in n:
			var x0: float = -reach + i * step
			var y0: float = -reach + j * step
			var mid: float = cone_lift(apex, climb, depth, x0 + step * 0.5, y0 + step * 0.5)
			if int(floorf(mid * levels + 0.5)) != level:
				continue
			var q: Array[Vector3] = []
			var nq: Array[Vector3] = []
			for at: Vector2 in [
				Vector2(x0, y0),
				Vector2(x0 + step, y0),
				Vector2(x0 + step, y0 + step),
				Vector2(x0, y0 + step)
			]:
				q.append(Vector3(at.x, at.y, rise * cone_lift(apex, climb, depth, at.x, at.y)))
				nq.append(_cone_normal(apex, climb, depth, rise, at))
			var flat: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
			m.tri(mat, [q[0], q[1], q[2]], [nq[0], nq[1], nq[2]], flat)
			m.tri(mat, [q[0], q[2], q[3]], [nq[0], nq[2], nq[3]], flat)


## The cone's lift at the tile-local point (x, y), 0 to 1 (see `cone`).
static func cone_lift(apex: Vector2, climb: Vector2, depth: float, x: float, y: float) -> float:
	var a: float = maxf(0.0, -climb.y * (y - apex.y))
	var b: float = maxf(0.0, -climb.x * (x - apex.x))
	return maxf(0.0, 1.0 - Vector2(a, b).length() / depth)


static func _cone_normal(
	apex: Vector2, climb: Vector2, depth: float, rise: float, at: Vector2
) -> Vector3:
	var a: float = maxf(0.0, -climb.y * (at.y - apex.y))
	var b: float = maxf(0.0, -climb.x * (at.x - apex.x))
	var r: float = Vector2(a, b).length()
	if r >= depth:
		return Vector3(0.0, 0.0, 1.0)
	if r < 1e-6:  # the apex itself: along the diagonal the cell climbs
		a = 0.7071
		b = 0.7071
		r = 1.0
	var gx: float = -(b / r) * -climb.x / depth if b > 0.0 else 0.0
	var gy: float = -(a / r) * -climb.y / depth if a > 0.0 else 0.0
	return Vector3(-rise * gx, -rise * gy, 1.0).normalized()


## The top piece's tongue on one front edge `a` to `b` at the top's height: the plateau's surface
## carried on over the face, a ragged lip whose edge lies exactly where the face's cap ends on
## screen. A point of the cap (on the face's plane, `drop` of the height below the crest) and a
## point of the top's plane `drop` tiles out and `drop` tiles along `a` to `b` project to the same
## texel in the 2:1 view, so the rim is the edge plus `(out + along) x drop`, by the wall's height
## in diamond heights (the wall is one, 64 texels). It stays inside the prism (it lies on the
## face's area) and ends at the tile edge.
static func tongue(m: BakeMesh, mat: StringName, a: Vector3, b: Vector3, seed_value: int) -> void:
	const NU: int = 64
	var along: Vector3 = (b - a).normalized()
	var out: Vector3 = _away(Vector3(-along.y, along.x, 0.0), (a + b) * 0.5)
	var noise: FastNoiseLite = _noise(seed_value)
	var reach: float = a.z * ArtRender.Z_PX / 64.0  # tiles of overhang per share of height
	var inner: PackedVector3Array = PackedVector3Array()
	var rim: PackedVector3Array = PackedVector3Array()
	for i: int in NU + 1:
		var u: float = float(i) / NU
		inner.append(a.lerp(b, u) - out * 0.01)
		rim.append(a.lerp(b, u) + (out + along) * (crest_drop(noise, u) * reach))
	for i: int in NU:
		_tris(m, mat, [inner[i], inner[i + 1], rim[i + 1], rim[i]], Vector3.BACK)


## A flat trim on the back edge of a raised top: the plateau's surface carried on past the edge `a`
## to `b`, at the top's height, by a ragged amount of at most `span` tiles (on screen `64 x span`
## texels up). Only the outline of the edge is ragged; nothing rises above the top plane. The amount
## runs from `ha` to `hb` (shares of `span`) at the two ends, with a ragged bump between when they
## are equal and a straight ramp when they differ, so trims of neighbouring cells meet at the tile
## edge.
static func trim(
	m: BakeMesh,
	mat: StringName,
	a: Vector3,
	b: Vector3,
	span: float,
	ha: float,
	hb: float,
	seed_value: int
) -> void:
	const NU: int = 64
	var along: Vector3 = (b - a).normalized()
	var out: Vector3 = _away(Vector3(-along.y, along.x, 0.0), (a + b) * 0.5)
	var noise: FastNoiseLite = _noise(seed_value)
	var inner: PackedVector3Array = PackedVector3Array()
	var rim: PackedVector3Array = PackedVector3Array()
	for i: int in NU + 1:
		var u: float = float(i) / NU
		var pin: float = smoothstep(0.0, 0.1, minf(u, 1.0 - u)) if ha == hb else 0.0
		var bump: float = (
			0.3 * noise.get_noise_2d(u * 9.0, 1.7) + 0.12 * noise.get_noise_2d(u * 31.0, 4.1)
		)
		var reach: float = span * clampf(lerpf(ha, hb, u) + pin * bump, 0.0, 1.0)
		inner.append(a.lerp(b, u) - out * 0.01)
		rim.append(a.lerp(b, u) + out * reach)
	for i: int in NU:
		_tris(m, mat, [inner[i], inner[i + 1], rim[i + 1], rim[i]], Vector3.BACK)


## The unit horizontal `dir` or its opposite, whichever points away from the tile centre at `mid`.
static func _away(dir: Vector3, mid: Vector3) -> Vector3:
	var side: float = dir.dot(mid)
	if side < 0.0 or (side == 0.0 and (dir.x < 0.0 or (dir.x == 0.0 and dir.y < 0.0))):
		return -dir
	return dir


## A quad as two flat triangles, its normal turned to the `toward` side.
static func _tris(
	m: BakeMesh,
	mat: StringName,
	q: Array[Vector3],
	toward: Vector3,
	e: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
) -> void:
	var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
	n = n if n.dot(toward) > 0.0 else -n
	m.tri(mat, [q[0], q[1], q[2]], [n, n, n], PackedFloat32Array([e[0], e[1], e[2]]))
	m.tri(mat, [q[0], q[2], q[3]], [n, n, n], PackedFloat32Array([e[0], e[2], e[3]]))
