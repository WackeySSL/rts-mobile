class_name PlacementInput
extends RefCounted
## What Placement.reason reads (ADR 0017 section 2), under the World's names, so the sim fills it
## from the World (`of_world`) and the view from its snapshot (ADR 0012 section 3: the view never
## reads the World), and both judge by the same code. For `of_world` the packed arrays are aliases
## of the source's (GDScript shares a packed array on assignment), so that input is read at once and
## not kept across a tick; `copy_of_world` copies every array. Pure data: no rule lives here.

## The map: its size in tiles, the terrain index per tile, the buildable flag per terrain index and
## the move cost per class and tile (class FOOT first).
var map_cols: int = 0
var map_rows: int = 0
var terrain: PackedByteArray = PackedByteArray()
var terrain_buildable: PackedByteArray = PackedByteArray()
var move_cost: PackedByteArray = PackedByteArray()
## The height level per tile (`World.height`, empty = flat) and the ramp clearance in tiles (ADR
## 0055 section 6): a ramp tile and every tile within that many steps of one is not buildable.
var height: PackedByteArray = PackedByteArray()
var ramp_clearance_tiles: int = 0
## The fog's `explored` (one block of `fog_cells` bytes per player), its block size and its players.
var explored: PackedByteArray = PackedByteArray()
var fog_cells: int = 0
var fog_player_count: int = 0
## The rows (owner, type, position in milli-tiles) and the type tables the rules read.
var owner: PackedInt32Array = PackedInt32Array()
var type_index: PackedInt32Array = PackedInt32Array()
var pos_x: PackedInt32Array = PackedInt32Array()
var pos_y: PackedInt32Array = PackedInt32Array()
## The deploy state per row (ADR 0063 section 3): a row with both above 0 sets up on its reserved
## footprint and counts as a building for CAP (`Placement._reach_and_cap`). Both are hashed and
## copied into the snapshot, so every input sees them. Empty = no row sets up.
var deploy_cell: PackedInt32Array = PackedInt32Array()
var ready_tick: PackedInt32Array = PackedInt32Array()
var type_speed: PackedInt32Array = PackedInt32Array()
var type_radius: PackedInt32Array = PackedInt32Array()
var type_foot_w: PackedInt32Array = PackedInt32Array()
var type_foot_h: PackedInt32Array = PackedInt32Array()
## Each type's exit and dock offsets (authored for the SOUTH side, (0, 0) = none) and the map's
## symmetry, which turn them to a building's facing (Buildings.facing): no footprint may cover a
## building's exit or dock tile (ADR 0060 section 5).
var type_exit_x: PackedInt32Array = PackedInt32Array()
var type_exit_y: PackedInt32Array = PackedInt32Array()
## Each type's `World.type_exit_front` (row 240): its exit keeps to the SOUTH and EAST walls.
var type_exit_front: PackedInt32Array = PackedInt32Array()
var type_dock_x: PackedInt32Array = PackedInt32Array()
var type_dock_y: PackedInt32Array = PackedInt32Array()
var map_symmetry: int = 0
## The rule ints (RulesDef): the reach from an own building, and the cap of buildings.
var build_reach_tiles: int = 0
var building_cap: int = 0


## The input of `world` as it stands: every field is the World's own array or int.
static func of_world(world: World) -> PlacementInput:
	var input: PlacementInput = PlacementInput.new()
	input.map_cols = world.map_cols
	input.map_rows = world.map_rows
	input.terrain = world.terrain
	input.terrain_buildable = world.terrain_buildable
	input.move_cost = world.move_cost
	input.height = world.height
	input.ramp_clearance_tiles = world.ramp_clearance_tiles
	input.explored = world.fog.explored
	input.fog_cells = world.fog.cells
	input.fog_player_count = world.fog.player_count
	input.owner = world.owner
	input.type_index = world.type_index
	input.pos_x = world.pos_x
	input.pos_y = world.pos_y
	input.deploy_cell = world.deploy_cell
	input.ready_tick = world.ready_tick
	input.type_speed = world.type_speed
	input.type_radius = world.type_radius
	input.type_foot_w = world.type_foot_w
	input.type_foot_h = world.type_foot_h
	input.type_exit_x = world.type_exit_x
	input.type_exit_y = world.type_exit_y
	input.type_exit_front = world.type_exit_front
	input.type_dock_x = world.type_dock_x
	input.type_dock_y = world.type_dock_y
	input.map_symmetry = world.map_symmetry
	input.build_reach_tiles = world.build_reach_tiles
	input.building_cap = world.building_cap
	return input


## The input of `world` as it stands, every array a copy (ADR 0038 section 4): for a reader that
## outlives the step, as the `PlayerView`, which a thread may hold while the World moves on. One
## `duplicate()` a field; it shares the buffer until the World's next write to it.
static func copy_of_world(world: World) -> PlacementInput:
	var input: PlacementInput = PlacementInput.of_world(world)
	input.terrain = world.terrain.duplicate()
	input.terrain_buildable = world.terrain_buildable.duplicate()
	input.move_cost = world.move_cost.duplicate()
	input.height = world.height.duplicate()
	input.explored = world.fog.explored.duplicate()
	input.owner = world.owner.duplicate()
	input.type_index = world.type_index.duplicate()
	input.pos_x = world.pos_x.duplicate()
	input.pos_y = world.pos_y.duplicate()
	input.deploy_cell = world.deploy_cell.duplicate()
	input.ready_tick = world.ready_tick.duplicate()
	input.type_speed = world.type_speed.duplicate()
	input.type_radius = world.type_radius.duplicate()
	input.type_foot_w = world.type_foot_w.duplicate()
	input.type_foot_h = world.type_foot_h.duplicate()
	input.type_exit_x = world.type_exit_x.duplicate()
	input.type_exit_y = world.type_exit_y.duplicate()
	input.type_exit_front = world.type_exit_front.duplicate()
	input.type_dock_x = world.type_dock_x.duplicate()
	input.type_dock_y = world.type_dock_y.duplicate()
	return input
