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
