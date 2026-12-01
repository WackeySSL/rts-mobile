class_name CraterRegions
extends RefCounted
## The crater sheet's table (ADR 0059 section 3, plan row P761): one PNG, `PATH`, baked by
## `tools/prerender/bake_crater.gd` from the models in `assets/art/models/fx/craters/`, holding
## three crater variants and the shell scorch. Per id: its rect on the sheet (art px, the 2x of
## the sheets), its anchor (texels from the rect's top left: the pit's ground point, which the game
## puts on the crater's ground point) and the radius of the ground circle its art draws,
## milli-tiles. The sheet is at 2x, so a crater of radius `r` is drawn at `draw_scale(id, r)`,
## `ART_SCALE * r / GROUND`, not at `r / GROUND`. The anchors and radii are the models',
## copied here so the game reads no tool file; a test holds the two equal. `DecalLayer` draws its
## craters from it and `MineLayer` its scorch (P766). View only, all static.

const PATH: String = "res://assets/art/decals/craters.png"
const SIZE: Vector2i = Vector2i(864, 200)
## `WorldSort.ART_SCALE`, copied: the bake loads this table without the autoloads `WorldSort`
## needs. A test holds the two equal.
const ART_SCALE: float = 0.5
const RECTS: Dictionary[StringName, Rect2i] = {
	&"crater_a": Rect2i(0, 0, 288, 160),
	&"crater_b": Rect2i(288, 0, 288, 160),
	&"crater_c": Rect2i(576, 0, 288, 160),
	&"scorch_shell": Rect2i(0, 160, 64, 40),
}
const ANCHORS: Dictionary[StringName, Vector2] = {
	&"crater_a": Vector2(144, 86),
	&"crater_b": Vector2(144, 86),
	&"crater_c": Vector2(144, 86),
	&"scorch_shell": Vector2(32, 21),
}
## The crater variants, in the order `DecalLayer` picks them by a crater's id.
const CRATERS: Array[StringName] = [&"crater_a", &"crater_b", &"crater_c"]
const SCORCH: StringName = &"scorch_shell"
const GROUND: Dictionary[StringName, int] = {
	&"crater_a": 1500,
	&"crater_b": 1500,
	&"crater_c": 1500,
	&"scorch_shell": 340,
}


static func region(id: StringName) -> Rect2i:
	return RECTS.get(id, Rect2i())


static func anchor(id: StringName) -> Vector2:
	return ANCHORS.get(id, Vector2.ZERO)


## The sheet, null when it is not in the project.
static func texture() -> Texture2D:
	return load(PATH) as Texture2D if ResourceLoader.exists(PATH) else null


## The sprite scale that draws `id`'s art with a ground circle of radius `radius_milli`: the art is
## at 2x (`ART_SCALE`), so at `radius_milli == GROUND[id]` the ground circle is the view's
## own `IsoProjection.ellipse_px`.
static func draw_scale(id: StringName, radius_milli: int) -> float:
	return ART_SCALE * float(radius_milli) / float(GROUND.get(id, 1))
