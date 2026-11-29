class_name SameSceneGroundBands
extends Resource
## The ground bands of the same-scene check (ADR 0053 section 8, plan row P656e):
## `tools/artgen/same_scene_ground.tres`. Not frozen like `same_scene.tres`: a band moves through
## review. The scene bands (saturation, triad share, density) are judged over a scene, each map of
## `maps` drawn in the kit as the ground layers draw it (ADR 0053 section 8's amendment of
## 2026-11-28); the key band over every kit piece.

@export var maps: PackedStringArray = PackedStringArray()  ## The scenes: map resources.
@export var sat_mean_max: float = 0.0  ## The ground's mean HSV saturation over a scene.
## The most of a scene's ground that may lie in a route triad's hue band (the frozen file's
## `faction_hues` and `faction_hue_band`) at a saturation of its `faction_sat_min` or more.
@export var triad_share_max: float = 0.0
## Terrains left out of the triad share (water: the kit's water is wholly in the blue band, P656e);
## a unit on them is judged by the readability band instead.
@export var triad_skip: PackedStringArray = PackedStringArray()
## The terrains each roster sprite's 32 px greyscale spread is measured on (the frozen
## `spread_min`): the frozen file's `terrains` and the ones it lacks.
@export var terrains: PackedStringArray = PackedStringArray()
@export var key_pixels_max: int = 0  ## Kit pixels in the key band (hue 300 +- 20, sat >= 0.30).
## Edges per 100 px squared at zoom 1.0 over a scene: at most the units' floor (the frozen
## `density.x`), so every sprite reads busier than the ground.
@export var density_max: float = 0.0
