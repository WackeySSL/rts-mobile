class_name UnitRig
extends Node2D
## A unit's rig. `sprites` holds the Hull, Turret and Shadow (null for a part the sheet lacks) and
## `kind` says which parts, so a rig in the pool fits any unit of its kind. The Ring is made once,
## at the first selection, and stays the rig's child, hidden, whoever the rig belongs to.
## `UnitLayer.Rig` is this class.
var kind: int = 0
var sprites: Array[Sprite2D] = [null, null, null]
var marker: UnitMarker = null
var ring: UnitRing = null
var turret_kick: Vector2 = Vector2.ZERO  ## What the Turret stands off its mount by life now.
var hull_kick: Vector2 = Vector2.ZERO  ## What the Hull stands off its rest by life now.
var idle: RigLife.Idle = RigLife.Idle.new()  ## The drive rumble and the look, on top of the kicks.
var pose: RigLife.Pose = RigLife.Pose.new()  ## What a squad's Hull shows (P142).
var damage: VehicleDamage.Parts = null  ## The Scar and Loose of a vehicle's Hull (P161).
var brace: int = -1  ## The brace step its Hull shows, an HQ vehicle setting up (P863).
var cargo: TankerCargo = null  ## A tanker's cargo bar (P84b).
var silhouette: RigSilhouette = null  ## Made with the rig when the walls are on (A7).
## The lift (px) the rig stands at on high ground or a ramp, and what its children are offset by
## for it: the rig node is at the sort point, `Relief.pad_px` below the ground point, and
## the sprites `Relief.sort_px` above it (ADR 0055 section 9). Zero on low ground.
var lift: int = 0
var shift: Vector2 = Vector2.ZERO
## The point (milli-tiles) the rig stands on, set once it is placed there by a tick it did not move
## in and off a dock (x -1 else), the relief it was lifted by and the ground point in px, without
## the sort pad. While all of it holds, `UnitLayer` leaves the position and the lift alone.
var rest_x: int = -1
var rest_y: int = -1
var rest_field: ReliefField = null
var rest_at: Vector2 = Vector2.ZERO
## Until when (idle-clock ms) nothing changes on the rig by itself, -1 while it is not calm, and
## what that was found with (`RigCalm`): whether it is a squad with a walk table, stood in the view
## rect and was shown, and its cell.
var calm_to: float = -1.0
var calm_walks: bool = false
var calm_in_view: bool = false
var calm_shown: bool = false
var calm_cell: int = 0
## The point (milli-tiles) and the field `lift_between` last read, and its answer (plan P893a).
var _lift_x: int = -1
var _lift_y: int = -1
var _lift_field: ReliefField = null
var _lift_memo: int = 0


## Moves the rig to lift `lift` (true when it goes from low to lifted or back); its parts keep
## their place to the ground point. A lifted rig's shadow and ring sort at z 0, a low one's at 2, 3.
func lift_to(to: int) -> bool:
	if lift == to:
		return false
	var moved_to: Vector2 = Vector2(0.0, -float(Relief.sort_px(to)))
	var delta: Vector2 = moved_to - shift
	var changed: bool = (to > 0) != (lift > 0)
	lift = to
	shift = moved_to
	for sprite: Sprite2D in sprites:
		if sprite != null:
			sprite.position += delta
	if ring != null:
		ring.position += delta
	if marker != null:
		marker.position += delta
	touch()
	if changed:
		if sprites[UnitLayer.SHADOW] != null:
			sprites[UnitLayer.SHADOW].z_index = (
				0 if to > 0 else WorldSort.Z_SHADOW - WorldSort.Z_SORT
			)
		ring_z()
	return changed


## The rig stands on (`x`, `y`) of `field` from now on, drawn at `at` (see `rest_x`). With `owes`
## its silhouette's look waits for the next frame: a rig at rest is not asked, so it is kept due.
func rest(x: int, y: int, field: ReliefField, at: Vector2, owes: bool) -> void:
	if owes and silhouette != null:
		silhouette.cover = -1
	rest_x = x
	rest_y = y
	rest_field = field
	rest_at = at


## The rig's Ring, a child after the Shadow at z 3, made once and kept when the rig is pooled.
func made_ring() -> UnitRing:
	if ring == null:
		ring = UnitRing.new()
		ring.name = "Ring"
		ring.z_index = WorldSort.Z_RING
		ring.z_as_relative = false
		ring.position = shift
		add_child(ring)
		move_child(ring, mini(1, get_child_count() - 1))
		ring_z()
	return ring


## Puts the Hull and the Turret, on its mount of hull frame `frame` of `sheet`, where the idle shake
## and the kicks have them; how many of the two there are.
func shake(sheet: IsoSheetDef, frame: int) -> int:
	var writes: int = 0
	if sprites[UnitLayer.HULL] != null:
		sprites[UnitLayer.HULL].position = hull_kick + idle.shake + shift
		writes += 1
	if sprites[UnitLayer.TURRET] != null:
		var mount: Vector2 = sheet.mount(frame) * WorldSort.ART_SCALE
		sprites[UnitLayer.TURRET].position = mount + turret_kick + idle.shake + shift
		writes += 1
	return writes


## The z of the ring: over the ground (3) when low, in the sorted world when lifted.
func ring_z() -> void:
	if ring == null:
		return
	ring.z_as_relative = lift > 0
	ring.z_index = 0 if lift > 0 else WorldSort.Z_RING


## The lift (px) of `field` at the point `alpha` of the way from (`x0`, `y0`) to (`x1`, `y1`), as
## `ReliefField.lift_between` reads it: the last answer again while the rig reads the same point of
## the same field (a rig that stands), so a standing rig reads no height byte (plan P893a).
func lift_between(field: ReliefField, x0: int, y0: int, x1: int, y1: int, alpha: float) -> int:
	var x: int = x1
	var y: int = y1
	if x0 != x1 or y0 != y1:
		x = x0 + int(float(x1 - x0) * alpha)
		y = y0 + int(float(y1 - y0) * alpha)
	if x != _lift_x or y != _lift_y or field != _lift_field:
		_lift_x = x
		_lift_y = y
		_lift_field = field
		_lift_memo = field.lift_at(x, y)
	return _lift_memo


## Tells the silhouettes, if the rig has them, that a part changed: their next step copies the
## parts again (plan P893a). Every write to the Hull or the Turret calls it.
func touch() -> void:
	if silhouette != null:
		silhouette.stale = true
