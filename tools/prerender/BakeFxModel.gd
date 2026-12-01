class_name BakeFxModel
extends Resource
## An effect flipbook's model (ADR 0059 section 3, plan row P760): one puff of raymarched value
## noise (`fx_volume.gdshader`) lit by the bake's sun, over `frames` frames of its life, each a
## `cell` x `cell` texel frame. The puff is born on its base: the anchor at `base` (fractions of
## the cell) is the ground point under it, which the game puts on the burning point or the ground
## point of a blast (ADR 0059 section 1). Its sphere sits on that point (its silhouette's bottom
## touches it), grows from `radius.x` to `radius.y` and rises `rise` (cell widths) as it ages.
## Data only; the model files are `assets/art/models/fx/<id>_fx.tres`, (c) AppCode ApS (ADR 0046).

const FRAMES_MAX: int = 32
const CELL_RANGE: Vector2i = Vector2i(32, 128)
## How far the noise reaches past a puff's radius, in radii: what `problems` keeps inside the cell.
const REACH: float = 1.35
## The most a channel of `shade_tint` may scale the rig's fill light.
const SHADE_TINT_MAX: float = 2.0

@export var fx_id: StringName = &""
@export var frames: int = 16
@export var cell: int = 96
@export var base: Vector2 = Vector2(0.5, 0.86)
@export var albedo: Color = Color(0.8, 0.79, 0.78)
@export var density: float = 2.0  ## Extinction inside the puff, per radius.
@export var radius: Vector2 = Vector2(0.16, 0.26)  ## At birth and at the end, cell widths.
@export var rise: float = 0.16  ## The centre's rise over the life, cell widths.
@export var erosion: Vector2 = Vector2(0.8, 1.3)  ## How deep the noise eats the edge, birth to end.
@export var noise_scale: float = 2.1  ## Noise cells per radius.
@export var warp: float = 1.2
@export var fade: float = 0.55  ## How much density the puff loses by its last frame.
@export var seed: int = 0
## The fill light's tint on this puff (linear multiplier on the rig's sky term): warms or cools
## the shadow side only; the sun-lit side keeps the rig's light. White leaves the bake as it was.
@export var shade_tint: Color = Color(1.0, 1.0, 1.0)


static func read(path: String) -> BakeFxModel:
	return load(path) as BakeFxModel if ResourceLoader.exists(path) else null


## The anchor, texels from the cell's top left: where the game puts the puff's base.
func anchor_px() -> Vector2:
	return base * float(cell)


## The puff's radius and its centre's height over the base at age `t` (0 to 1), in texels.
func radius_px(t: float) -> float:
	return lerpf(radius.x, radius.y, t) * float(cell)


func lift_px(t: float) -> float:
	return radius_px(t) + rise * t * float(cell)


## What is wrong, one line each: the counts out of range, a puff that can reach the cell's edge
## (its centre's lift is screen-up for the iso camera at the bake's projection).
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if fx_id == &"":
		found.append("an fx model needs an fx_id")
	if frames < 1 or frames > FRAMES_MAX:
		found.append("%s: frames %d, not 1 to %d" % [fx_id, frames, FRAMES_MAX])
	if cell < CELL_RANGE.x or cell > CELL_RANGE.y:
		found.append("%s: cell %d, not %d to %d" % [fx_id, cell, CELL_RANGE.x, CELL_RANGE.y])
	if radius.x <= 0.0 or radius.y < radius.x or density <= 0.0 or fade < 0.0 or fade >= 1.0:
		found.append("%s: radius, density or fade out of range" % fx_id)
	for channel: float in [shade_tint.r, shade_tint.g, shade_tint.b]:
		if channel < 0.0 or channel > SHADE_TINT_MAX:
			found.append(
				"%s: shade_tint %s, each channel 0 to %s" % [fx_id, shade_tint, SHADE_TINT_MAX]
			)
			break
	var at: Vector2 = anchor_px()
	for t: float in [0.0, 1.0]:
		var reach: float = radius_px(t) * REACH
		var centre: float = at.y - lift_px(t)
		if centre - reach < 1.0 or at.y + radius_px(t) * (REACH - 1.0) > cell - 1.0:
			found.append("%s: the puff reaches the cell's top or bottom edge" % fx_id)
		if at.x - reach < 1.0 or at.x + reach > cell - 1.0:
			found.append("%s: the puff reaches the cell's side" % fx_id)
	return found


## Where the models in `dir` (`*_fx.tres`) and the game's table disagree, one line each: a kind
## with no model or no row, an anchor, a cell or a frame count that differs. `anchors` maps a kind
## to its anchor (`FxRegions.ANCHORS`).
static func table_problems(
	dir: String, anchors: Dictionary, cell: int, frames: int
) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var seen: Array[StringName] = []
	var files: PackedStringArray = (
		DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
	)
	for file: String in files:
		if not file.ends_with("_fx.tres"):
			continue
		var model: BakeFxModel = read(dir.path_join(file))
		var kind: StringName = model.fx_id
		seen.append(kind)
		if not anchors.has(kind):
			found.append("%s: no row in the game's table" % kind)
		elif not (anchors[kind] as Vector2).is_equal_approx(model.anchor_px()):
			found.append(
				(
					"%s: anchor %s in the table, %s in the model"
					% [kind, anchors[kind], model.anchor_px()]
				)
			)
		if model.cell != cell or model.frames != frames:
			found.append(
				(
					"%s: %d frames of %d px, the table's are %d of %d"
					% [kind, model.frames, model.cell, frames, cell]
				)
			)
	for kind: StringName in anchors:
		if kind not in seen:
			found.append("%s: in the game's table, no model in %s" % [kind, dir])
	return found
