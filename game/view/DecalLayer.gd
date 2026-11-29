class_name DecalLayer
extends Node2D
## The ground decals at z 1 (ADR 0023 section 2, plan P115): under the unit shadows (2), the rings
## (3) and the fog (4), so a unit standing in front of a building stands on its cast shadow. It
## holds the building shadows, sprites that are regions of the atlas's unsorted page (P237; all of
## them are one draw call), and the craters that destroyed buildings leave, sprites of one texture
## (`crater_texture`, `decals/crater.svg`, a second call and only once a crater exists). The
## shadows are children of `Shadows` and the craters of `Craters`, in that order, so a shadow that
## is added later never splits the craters' batch. The layer draws nothing itself and does no work
## in a frame: `BuildingLayer` adds and removes the sprites when the rows change.
## A crater is the art's ground circle (radius `CRATER_ART_RADIUS_MILLI`) scaled to the radius it
## is given; the art is centred on the pit. When the art is not in the project (P105 brings it) a
## crater is not drawn, and a texture assigned to `crater_texture` stands in (tests do).

const Z_DECALS: int = 1
const CRATER_ART: String = "res://assets/art/svg/decals/crater.svg"
## The radius of the ground circle that the crater art draws, milli-tiles (STYLE.md "Fields").
const CRATER_ART_RADIUS_MILLI: int = 1500

## SPIKE (FX1): the baked crater and shell scorch of the changed look, and the radius (milli-tiles)
## at which each picture's ground fades out; the bake's art px are two per world px.
const FX1_CRATER: String = "res://assets/art/fx1_spike/fx1_crater.png"
const FX1_SCORCH: String = "res://assets/art/fx1_spike/fx1_scorch.png"
const FX1_CRATER_EDGE_MILLI: float = 1080.0
const FX1_SCORCH_EDGE_MILLI: float = 360.0
const FX1_SCORCH_CAP: int = 48

var crater_texture: Texture2D = null  ## Null: no crater art, so `add_crater` draws nothing.
var _scorch_texture: Texture2D = null
var _scorches: Node2D = null

var _shadows: Node2D = Node2D.new()
var _craters: Node2D = Node2D.new()
var _lifted: Node2D = null  ## The lifted craters' node in the sorted world (`add_crater`).


func _init() -> void:
	z_index = Z_DECALS
	z_as_relative = false
	_shadows.name = "Shadows"
	_craters.name = "Craters"
	add_child(_shadows)
	add_child(_craters)
	crater_texture = crater_art()
	if FxLook.changed():
		crater_texture = load(FX1_CRATER) as Texture2D
		_scorch_texture = load(FX1_SCORCH) as Texture2D
		_scorches = Node2D.new()
		_scorches.name = "Scorches"
		add_child(_scorches)
		move_child(_scorches, _craters.get_index())


## The crater art (`CRATER_ART`), null when it is not in the project. `MineLayer`'s scorch is it.
static func crater_art() -> Texture2D:
	return load(CRATER_ART) as Texture2D if ResourceLoader.exists(CRATER_ART) else null


## Takes `shadow`, a building's cast shadow, as a child of the layer.
func add_shadow(shadow: Sprite2D) -> void:
	_shadows.add_child(shadow)


## Gives `shadow` up and frees it.
func remove_shadow(shadow: Sprite2D) -> void:
	if shadow.get_parent() == _shadows:  # A lifted building's shadow is its node's child.
		_shadows.remove_child(shadow)
	shadow.queue_free()


## The shadows the layer holds.
func shadow_count() -> int:
	return _shadows.get_child_count()


## Leaves a crater of ground radius `radius_milli` at the world px `at`; false, with nothing drawn,
## when there is no crater texture. A crater on relief (`lift` px above the flat ground, with the
## sorted world `world`) lies on the plateau top, in the sorted world (P687b): its picture at `at`,
## its sort point at the front of its ground circle plus half a diamond and `Relief.pad_px`, so it
## is drawn after every top it covers and before the low ground in front of the cliff.
func add_crater(at: Vector2, radius_milli: int, lift: int = 0, world: Node2D = null) -> bool:
	if crater_texture == null:
		return false
	var crater: Sprite2D = Sprite2D.new()
	crater.name = "Crater"
	crater.texture = crater_texture
	crater.position = at
	crater.scale = Vector2.ONE * (float(radius_milli) / CRATER_ART_RADIUS_MILLI)
	if _scorch_texture != null:  # SPIKE (FX1): the bake's edge, a little past the given radius.
		crater.scale = Vector2.ONE * (0.5 * 1.2 * float(radius_milli) / FX1_CRATER_EDGE_MILLI)
	if lift <= 0 or world == null:
		_craters.add_child(crater)
		return true
	var key: float = (
		float(lift + Relief.pad_px(lift))
		+ IsoProjection.ellipse_px(radius_milli).y
		+ IsoProjection.HALF_H
	)
	crater.position.y += key
	crater.offset.y = -key / crater.scale.y
	_lifted_holder(world).add_child(crater)
	return true


## SPIKE (FX1): a shell's scorch of ground radius `radius_milli` at the world px `at`; the oldest
## of `FX1_SCORCH_CAP` is reused. Nothing without the changed look.
func add_scorch(at: Vector2, radius_milli: int) -> void:
	if _scorch_texture == null:
		return
	var mark: Sprite2D = null
	if _scorches.get_child_count() >= FX1_SCORCH_CAP:
		mark = _scorches.get_child(0) as Sprite2D
		_scorches.move_child(mark, -1)
	else:
		mark = Sprite2D.new()
		mark.texture = _scorch_texture
		_scorches.add_child(mark)
	mark.position = at
	mark.scale = Vector2.ONE * (0.5 * float(radius_milli) / FX1_SCORCH_EDGE_MILLI)


## The y-sorted node in `world` that holds the lifted craters, made on first use.
func _lifted_holder(world: Node2D) -> Node2D:
	if _lifted == null or not is_instance_valid(_lifted) or _lifted.get_parent() != world:
		_lifted = Node2D.new()
		_lifted.name = "LiftedCraters"
		_lifted.y_sort_enabled = true
		world.add_child(_lifted)
	return _lifted


## The craters the layer holds, lifted ones included.
func crater_count() -> int:
	return _craters.get_child_count() + lifted_crater_count()


## The craters on relief, in the sorted world.
func lifted_crater_count() -> int:
	return _lifted.get_child_count() if _lifted != null and is_instance_valid(_lifted) else 0


## The lifted crater `index` (`lifted_crater_count`).
func lifted_crater(index: int) -> Sprite2D:
	return _lifted.get_child(index) as Sprite2D


## Forgets every shadow and crater (a new match).
func clear() -> void:
	if _lifted != null and is_instance_valid(_lifted):
		for child: Node in _lifted.get_children():
			_lifted.remove_child(child)
			child.queue_free()
	for node: Node2D in [_shadows, _craters, _scorches]:
		if node == null:
			continue
		for child: Node in node.get_children():
			node.remove_child(child)
			child.queue_free()
