class_name BakeCraterModel
extends Resource
## A crater's or a shell scorch's model (ADR 0059 section 3, plan row P761): a heightfield on a
## square grid mesh (no polar creases) of the ground inside the circle of radius `ground_milli`,
## the bowl, the thrown rim and the lumps given as fractions of that radius, coloured from the
## soot of the pit out to the earth of the rim and see-through at the circle, so the decal fades
## into whatever ground it lies on. A few debris blocks lie on the rim. The model's origin, the
## centre of the pit on the ground, is the anchor: the texel of its cell that the game puts on the
## crater's ground point. The ground circle at `ground_milli` is then the 2:1 ellipse
## `ground_half_px` round the anchor, the circle of radius `CraterRegions.GROUND` that the game
## draws at `CraterRegions.draw_scale`. Data only; the model files are
## `assets/art/models/fx/craters/<id>.tres`, (c) AppCode ApS (ADR 0046).

const GRID_RANGE: Vector2i = Vector2i(16, 256)
const DEBRIS_MAX: int = 64
## The radius (fraction of the ground radius) where the heightfield is back to flat: the ground
## circle itself lies on the ground plane, so its ellipse is exact.
const FLAT_FROM: float = 0.97

@export var crater_id: StringName = &""
@export var cell: Vector2i = Vector2i(288, 160)  ## Art px (the 2x of the sheets).
@export var anchor: Vector2 = Vector2(144, 86)  ## The pit's ground point, art px from top left.
@export var ground_milli: int = 1500
@export var grid: int = 128  ## Grid cells along the square's side.
@export var pit_radius: float = 0.56
@export var pit_depth: float = 0.15
@export var rim_radius: float = 0.58
@export var rim_height: float = 0.07
@export var rim_width: float = 0.12
@export var ejecta: float = 0.025
@export var lumps: float = 0.014
@export var wobble: float = 0.06  ## How far the pit's edge wanders, fractions of the radius.
@export var scorch_reach: float = 0.7  ## How far out the soot reaches, fractions of the radius.
@export var fade_from: float = 0.8  ## Where the decal starts to turn see-through.
@export var earth: Color = Color(0.40, 0.33, 0.25)
@export var soot: Color = Color(0.06, 0.055, 0.05)
@export var rock: Color = Color(0.30, 0.27, 0.23)
@export var debris: int = 22
@export var seed: int = 0


static func read(path: String) -> BakeCraterModel:
	return load(path) as BakeCraterModel if ResourceLoader.exists(path) else null


## The ground radius, tiles (the rig's world unit).
func radius_tiles() -> float:
	return float(ground_milli) / 1000.0


## The half-axes of the ground circle's ellipse on the canvas, art px: the circle seen by the
## rig's camera (`BakeRig`), so `IsoProjection.ellipse_px(ground_milli)` over `ART_SCALE`.
func ground_half_px() -> Vector2:
	var across: float = radius_tiles() * BakeRig.px_per_unit()
	return Vector2(across, across * BakeRig.elevation_sin())


## The height of the ground over the plane at (`x`, `z`) in fractions of the radius, also in
## fractions of the radius: the bowl, the rim, the thrown earth and the lumps, flat from
## `FLAT_FROM` out.
func height(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)
	if r >= FLAT_FROM:
		return 0.0
	var ang: float = atan2(z, x)
	var phase: float = float(seed % 97) * 0.37
	var edge: float = wobble * (0.6 * sin(ang * 5.0 + 1.3 + phase) + 0.4 * sin(ang * 9.0 + 0.4))
	var inner: float = clampf(r / (pit_radius + edge), 0.0, 1.0)
	var bowl: float = -pit_depth * pow(1.0 - inner * inner, 2.0)
	var rim: float = rim_height * exp(-pow((r - rim_radius - edge) / rim_width, 2.0))
	var thrown: float = (
		ejecta * exp(-pow((r - 0.75) / 0.2, 2.0)) * (0.6 + 0.4 * sin(ang * 13.0 + phase))
	)
	var bumps: float = lumps * (noise(x * 9.0, z * 9.0, 1) * 2.0 - 1.0)
	var window: float = 1.0 - smoothstep(FLAT_FROM - 0.12, FLAT_FROM, r)
	return (bowl + rim + thrown + bumps) * window


## The colour of the ground at (`x`, `z`), fractions of the radius: soot in the pit fading to the
## earth of the rim, a grain over both, see-through from `fade_from` to the circle.
func colour(x: float, z: float) -> Color:
	var r: float = sqrt(x * x + z * z)
	var grain: float = noise(x * 14.0, z * 14.0, 2)
	var patch: float = noise(x * 4.0, z * 4.0, 3)
	var reach: float = scorch_reach * (0.85 + 0.3 * patch)
	var burnt: float = 1.0 - smoothstep(reach * 0.5, reach, r)
	var c: Color = earth.lerp(earth.darkened(0.35), grain * 0.7 + patch * 0.3)
	c = c.lerp(soot.lerp(soot.lightened(0.25), grain * 0.6), burnt)
	var ragged: float = fade_from * (0.8 + 0.3 * noise(x * 6.0, z * 6.0, 4))
	var thin: float = smoothstep(rim_radius + 0.1, 1.0, r) * (1.0 - grain) * 0.5
	c.a = (1.0 - smoothstep(minf(ragged, 0.96), 1.0, r)) * (1.0 - thin)
	return c


## Smooth value noise in 0 to 1 at (`x`, `z`) in noise cells, three octaves, from an integer hash
## of the cell corners, `seed` and `layer`: the same inputs give the same value on every machine.
func noise(x: float, z: float, layer: int) -> float:
	var total: float = 0.0
	var weight: float = 0.0
	var amp: float = 1.0
	for octave: int in 3:
		var f: float = float(1 << octave)
		total += amp * _value(x * f, z * f, layer * 7 + octave)
		weight += amp
		amp *= 0.5
	return total / weight


func _value(x: float, z: float, layer: int) -> float:
	var i: int = floori(x)
	var j: int = floori(z)
	var u: float = smoothstep(0.0, 1.0, x - float(i))
	var v: float = smoothstep(0.0, 1.0, z - float(j))
	var a: float = lerpf(_hash(i, j, layer), _hash(i + 1, j, layer), u)
	var b: float = lerpf(_hash(i, j + 1, layer), _hash(i + 1, j + 1, layer), u)
	return lerpf(a, b, v)


func _hash(i: int, j: int, layer: int) -> float:
	var h: int = (i * 374761393 + j * 668265263 + (seed + layer * 1013) * 2246822519) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((h ^ (h >> 16)) & 0xFFFF) / 65535.0


## How far the rim and the lumps rise above the plane at most, art px up the screen.
func rise_px() -> float:
	var top: float = (rim_height + ejecta + lumps * 1.6) * radius_tiles()
	return top * BakeRig.px_per_unit() * sqrt(1.0 - pow(BakeRig.elevation_sin(), 2.0))


## What is wrong, one line each: the counts out of range, a ground circle or a rim that reaches
## the cell's edge (a texel of margin on every side, so no ink is on the edge).
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if crater_id == &"":
		found.append("a crater model needs a crater_id")
	if grid < GRID_RANGE.x or grid > GRID_RANGE.y:
		found.append("%s: grid %d, not %d to %d" % [crater_id, grid, GRID_RANGE.x, GRID_RANGE.y])
	if debris < 0 or debris > DEBRIS_MAX:
		found.append("%s: debris %d, not 0 to %d" % [crater_id, debris, DEBRIS_MAX])
	if ground_milli <= 0 or pit_radius <= 0.0 or rim_radius >= FLAT_FROM or fade_from >= 1.0:
		found.append("%s: ground_milli, pit, rim or fade out of range" % crater_id)
		return found
	var half: Vector2 = ground_half_px()
	if anchor.x - half.x < 1.0 or anchor.x + half.x > float(cell.x) - 1.0:
		found.append("%s: the ground circle reaches the cell's side" % crater_id)
	if anchor.y + half.y > float(cell.y) - 1.0 or anchor.y - half.y - rise_px() < 1.0:
		found.append(
			"%s: the ground circle or the rim reaches the cell's top or bottom" % crater_id
		)
	return found


## Where `models` and the game's table disagree, one line each: an id with no model or no row, a
## rect whose size is not the model's cell, an anchor or a ground radius that differs. `rects`,
## `anchors` and `grounds` are `CraterRegions.RECTS`, `ANCHORS` and `GROUND`.
static func table_problems(
	models: Array[BakeCraterModel], rects: Dictionary, anchors: Dictionary, grounds: Dictionary
) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var seen: Array[StringName] = []
	for model: BakeCraterModel in models:
		var id: StringName = model.crater_id
		seen.append(id)
		if not rects.has(id):
			found.append("%s: no row in the game's table" % id)
			continue
		if (rects[id] as Rect2i).size != model.cell:
			found.append("%s: rect %s, the model's cell is %s" % [id, rects[id], model.cell])
		if not (anchors.get(id, Vector2(-1, -1)) as Vector2).is_equal_approx(model.anchor):
			found.append(
				"%s: anchor %s in the table, %s in the model" % [id, anchors.get(id), model.anchor]
			)
		if int(grounds.get(id, -1)) != model.ground_milli:
			found.append(
				(
					"%s: ground %s in the table, %d in the model"
					% [id, grounds.get(id), model.ground_milli]
				)
			)
	for id: StringName in rects:
		if id not in seen:
			found.append("%s: in the game's table, no model" % id)
	return found


## The models in `dir`, sorted by file name.
static func read_all(dir: String) -> Array[BakeCraterModel]:
	var found: Array[BakeCraterModel] = []
	if not DirAccess.dir_exists_absolute(dir):
		return found
	var files: PackedStringArray = DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if file.ends_with(".tres"):
			var model: BakeCraterModel = read(dir.path_join(file))
			if model != null:
				found.append(model)
	return found
