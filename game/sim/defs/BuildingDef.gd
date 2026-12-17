class_name BuildingDef
extends UnitDef
## A building type (ADR 0017 section 1, ADR 0018 section 9): a UnitDef with a footprint. Data gives
## it speed 0, radius 0 and armour Building (a data test pins all three). The sim copies these
## into World at match start, as for UnitDef. Offsets and the footprint are in tiles.

## Width and height in tiles, at most 3 x 3. 1 x 1 by default, so a definition built in a test is
## a valid footprint.
@export var footprint: Vector2i = Vector2i(1, 1)
## Power made (above 0) or used (below 0).
@export var power: int = 0
## The tab whose queue this building lets the player use: -1 none, else a World.Tab.
@export_enum("None:-1", "Structures:0", "Infantry:1", "Vehicles:2", "Flight:3", "Research:4")
var produces: int = -1
## The unit that comes with the building when the player places it (the refinery's harvester).
## Null = none.
@export var free_unit: UnitDef
## The cell a harvester unloads at, and the cell a produced unit appears at: tile offsets from the
## footprint's origin (its top-left tile), authored for the south side of a square footprint on its
## ring. The sim turns them to the side that faces the map's centre (Buildings.facing, ADR 0033).
## A dock of (0, 0) means none and is never turned.
@export var dock: Vector2i = Vector2i.ZERO
@export var exit: Vector2i = Vector2i.ZERO
## The exit keeps to the SOUTH and EAST walls (row 240, Michael 2026-12-16, the ADR 0033 and ADR
## 0060 amendment): a building that faces NORTH sends its units out of its EAST wall and one that
## faces WEST out of its SOUTH wall (Buildings.exit_facing). The infantry halls set it.
@export var exit_front_walls: bool = false
## How far behind the exit tile's centre the door plane lies, in milli-tiles (ADR 0060 section 2):
## above 0 a unit of this producer is born inside the doorway and drives out. 0: it appears on the
## exit tile as ever.
@export var door_depth_milli: int = 0
## The depth for a building facing EAST or WEST, whose side walls stand closer to the exit cell than
## the south wall; 0 means it uses `door_depth_milli`.
@export var door_depth_e_milli: int = 0

## The superweapon of a strike building (ADR 0023 section 10), all 0 and no weapon for every other
## building: the kind (0 none, 1 rupture, 2 blackout, 3 reveal), the ticks from completion (and
## from each firing; a Reveal building has the one charge) until it may fire, the radius around
## the target point in milli-tiles, the rupture's warning in ticks, the blackout's length
## in ticks, and the rupture's weapon (a WeaponDef, so its damage goes through the armour percents).
@export_enum("None:0", "Rupture:1", "Blackout:2", "Reveal:3") var strike_kind: int = 0
@export var charge_ticks: int = 0
@export var strike_radius: int = 0
@export var strike_delay: int = 0
@export var strike_ticks: int = 0
@export var strike_weapon: WeaponDef

## The landing pads of an airfield (ADR 0036 section 2): their number, and one tile offset from the
## footprint origin each, inside the footprint. 0 pads = not an airfield.
@export var pads: int = 0
@export var pad_offsets: Array[Vector2i] = []

## A radar building (ADR 0047 section 3): the Signal Mast and the Relay Post. A player whose
## complete radar buildings are all switched off by a Dusk Array has a dark radar scope (`Radar`).
@export var radar: bool = false
