class_name DecalLayer
extends Node2D
## The ground decals at z 1 (ADR 0023 section 2, plan P115): under the unit shadows (2), the rings
## (3) and the fog (4), so a unit standing in front of a building stands on its cast shadow. It
## holds the building shadows, sprites that are regions of the atlas's unsorted page (P237; all of
## them are one draw call), and the craters that destroyed buildings leave, sprites of one texture
## (`crater_texture`, the baked sheet `decals/craters.png`, a second call and only once a crater
## exists). The shadows are children of `Shadows` and the craters of `Craters`, in that order, so a
## shadow that is added later never splits the craters' batch. The layer draws nothing itself and
## does no work in a frame: `BuildingLayer` adds and removes the sprites when the rows change.
## A crater is one of the sheet's three variants (P766, `CraterRegions.CRATERS`, picked by the
## crater's id with `LifeClock.pick`, so a crater looks the same each time it is drawn), its ground
## circle scaled to the radius it is given (`CraterRegions.draw_scale`) and its pit's ground point
## (the variant's anchor) on the crater's ground point. With no sheet a crater is not drawn, and a
## texture assigned to `crater_texture` stands in (tests do).
## The shells' scorches and the bombs' craters (P753) are two pooled rings (`GroundMarks`, children
## `Scorches` and `BombCraters` after `Craters`) of the same sheet, sized by `LifeSettings`; their
## oldest fades when a ring is full. `EffectsLayer` adds them under its fog rules and moves their
## fade on match time (`follow_marks`).

const Z_DECALS: int = 1
const SALT_CRATER: int = 0x6C000000  ## `LifeClock.pick`'s salt for a crater's variant.

var crater_texture: Texture2D = null  ## Null: no crater sheet, so `add_crater` draws nothing.

var _shadows: Node2D = Node2D.new()
var _craters: Node2D = Node2D.new()
var _lifted: Node2D = null  ## The lifted craters' node in the sorted world (`add_crater`).
var _scorches: GroundMarks = GroundMarks.new()
var _bomb_craters: GroundMarks = GroundMarks.new()


func _init() -> void:
	z_index = Z_DECALS
	z_as_relative = false
	_shadows.name = "Shadows"
	_craters.name = "Craters"
	add_child(_shadows)
	add_child(_craters)
	_scorches.name = "Scorches"
	_bomb_craters.name = "BombCraters"
	add_child(_scorches)
	add_child(_bomb_craters)
	crater_texture = CraterRegions.texture()


## The variant of the crater `id` (`CraterRegions.CRATERS`): the same for the same id.
static func crater_variant(id: int) -> StringName:
	var craters: Array[StringName] = CraterRegions.CRATERS
	return craters[LifeClock.pick(id, SALT_CRATER, craters.size())]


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


## A sprite of the sheet `texture`'s crater `variant` with its pit's ground point (the variant's
## anchor) on `at` and its ground circle of radius `radius_milli` (the gallery draws one too).
static func crater_sprite(
	texture: Texture2D, variant: StringName, at: Vector2, radius_milli: int
) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.region_enabled = true
	sprite.region_rect = Rect2(CraterRegions.region(variant))
	sprite.centered = false
	sprite.offset = -CraterRegions.anchor(variant)
	sprite.position = at
	sprite.scale = Vector2.ONE * CraterRegions.draw_scale(variant, radius_milli)
	return sprite


## Leaves a crater of ground radius `radius_milli` at the world px `at`, the variant of `id` (a
## building's id, a rupture's landing point); false, with nothing drawn, when there is no crater
## texture. A crater on relief (`lift` px above the flat ground, with the
## sorted world `world`) lies on the plateau top, in the sorted world (P687b): its picture at `at`,
## its sort point at the front of its ground circle plus half a diamond and `Relief.pad_px`, so it
## is drawn after every top it covers and before the low ground in front of the cliff.
func add_crater(
	at: Vector2, radius_milli: int, lift: int = 0, world: Node2D = null, id: int = 0
) -> bool:
	if crater_texture == null:
		return false
	var crater: Sprite2D = crater_sprite(crater_texture, crater_variant(id), at, radius_milli)
	crater.name = "Crater"
	if lift <= 0 or world == null:
		_craters.add_child(crater)
		return true
	var key: float = (
		float(lift + Relief.pad_px(lift))
		+ IsoProjection.ellipse_px(radius_milli).y
		+ IsoProjection.HALF_H
	)
	crater.position.y += key
	crater.offset.y -= key / crater.scale.y
	_lifted_holder(world).add_child(crater)
	return true


## Leaves a shell's scorch (`CraterRegions.SCORCH` at its own ground radius) with its ground point
## on the world px `at`, born at match time `born_ms`, in the scorch ring of `life`.
func add_scorch(at: Vector2, born_ms: int, life: LifeSettings) -> void:
	var scorch: StringName = CraterRegions.SCORCH
	_scorches.texture = crater_texture
	_scorches.add(
		scorch, at, CraterRegions.GROUND[scorch], born_ms, life.scorch_slots, life.scorch_fade_ms
	)


## Leaves a bomb's crater (the variant of `id`, ground radius `life.bomb_crater_milli`) on the world
## px `at`, shown from match time `born_ms` (its landing), in the bomb craters' ring of `life`.
func add_bomb_crater(at: Vector2, id: int, born_ms: int, life: LifeSettings) -> void:
	_bomb_craters.texture = crater_texture
	_bomb_craters.add(
		crater_variant(id),
		at,
		life.bomb_crater_milli,
		born_ms,
		life.bomb_crater_slots,
		life.scorch_fade_ms
	)


## Shows the marks born by match time `now_ms` and fades the oldest of each full ring.
func follow_marks(now_ms: int) -> void:
	_scorches.follow(now_ms)
	_bomb_craters.follow(now_ms)


## The scorch ring and the bomb craters' ring (tests and the shots read them).
func scorches() -> GroundMarks:
	return _scorches


func bomb_craters() -> GroundMarks:
	return _bomb_craters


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


## Forgets every shadow, crater and mark (a new match).
func clear() -> void:
	if _lifted != null and is_instance_valid(_lifted):
		for child: Node in _lifted.get_children():
			_lifted.remove_child(child)
			child.queue_free()
	_scorches.clear()
	_bomb_craters.clear()
	for node: Node2D in [_shadows, _craters]:
		for child: Node in node.get_children():
			node.remove_child(child)
			child.queue_free()
