class_name CameraKey
extends Resource
## One camera keyframe of a demo script (plan row C1, ADR 0058 section 6): from `tick` on the camera
## is centred on `cell` at `zoom` (`zoom_tall` in the 9:16 shape, 0 = the same). Between two keys
## the camera moves with Godot's `ease()` on the later key's `ease_curve` (1 linear, below 0 in and
## out, see `@GlobalScope.ease`). Tools only: nothing in the game loads it.

@export var tick: int = 0
## The tile the view centres on (the middle of the tile).
@export var cell: Vector2i = Vector2i.ZERO
@export var zoom: float = 1.0
@export var zoom_tall: float = 0.0
@export var ease_curve: float = -2.0


## The zoom in `shape` (DemoScript.SHAPE_WIDE or SHAPE_TALL).
func zoom_for(shape: StringName) -> float:
	return zoom_tall if shape == DemoScript.SHAPE_TALL and zoom_tall > 0.0 else zoom
