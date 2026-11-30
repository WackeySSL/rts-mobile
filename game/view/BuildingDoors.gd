class_name BuildingDoors
extends RefCounted
## The doors of the buildings in the match view (P797, ADR 0060 sections 6, 8 and 9), kept out of
## `BuildingLayer`: a one-shot element beside the `anim` loop. A building whose sheet has the door
## part of its side (`door` on the +y wall for SOUTH, `door_e` on the +x wall for EAST, by
## `Buildings.facing`; NORTH and WEST are hidden walls) gets one `Door` child, after its Body and
## `Anim`, hidden at rest: frame 0 is the first opening step, the hull draws the shut door.
## The sequence is open, hold, close, all on match time (`LifeClock`), so a pause freezes it:
## - open while the producer's `exit_left` (its gate timer) is above 0: the frame follows the part
##   of the opening done, `(span - exit_left + alpha) / span`, where `span` is the largest timer
##   seen since the door was last shut (the first one), so no rule number is read here;
## - hold fully open while a row with `exit_left` above 0 and a speed (a leaving unit, not the
##   producer) stands inside the footprint, at most `life.door_hold_max_ms` from the tick it began;
## - close over `life.door_close_ms` from the tick the hold ended, the frames backwards, then hide.
## The transitions are stamped with their tick's match time, so a door is the same at a tick and
## alpha on every device. A site, a blackout (`offline_until`) and damage stage 2 (KRITISK) hide the
## door and end its sequence, as they hold `anim`; a building not shown (an enemy's off the seen
## tiles) is not written, so an enemy's door moves only where the local player sees it. Ghosts get
## none. `reduced` keeps doors. A region is written only when the frame changes; nothing is made
## per frame.

const DOOR: StringName = &"door"  ## The +y wall's door, for a building that faces SOUTH.
const DOOR_E: StringName = &"door_e"  ## The +x wall's door, for EAST.
const DOOR_NODE: StringName = &"Door"
const HIDDEN: int = -1  ## The frame of a door at rest: not drawn.
const NO_COLUMN: PackedInt32Array = []  ## What `exit_column` gives a snapshot without the column.

## The doors of the match: the entries that have one.
var doors: Array[BuildingLayer.Entry] = []
## The region writes and the shows and hides so far (`BuildingLayer.life_writes` adds them).
var writes: int = 0


## One building's door: its sprite, frames and where its sequence is.
class Door:
	var sprite: Sprite2D = null
	var base: int = -1  ## Frame 0 in the atlas's region table.
	var frames: int = 1
	var shown: int = HIDDEN  ## The frame the sprite shows; HIDDEN while it is not drawn.
	var span: int = 0  ## The gate ticks of the opening under way (its largest timer); 0 shut.
	var hold_from_ms: float = -1.0  ## The match time the hold began; -1 none.
	var close_from_ms: float = -1.0  ## The match time the closing began; -1 none.


## The door part of a building facing `facing` (`Buildings.Facing`); empty for a hidden wall.
static func part_for(facing: int) -> StringName:
	if facing == Buildings.Facing.SOUTH:
		return DOOR
	if facing == Buildings.Facing.EAST:
		return DOOR_E
	return &""


## The `exit_left` column of `snap` (ADR 0060 section 2, P791): a producer's gate ticks left, a
## leaving unit's steps left. Empty for a snapshot without it, where every door stays at rest.
static func exit_column(snap: MatchSnapshot) -> PackedInt32Array:
	var column: Variant = snap.get(&"exit_left")
	return column if column is PackedInt32Array else NO_COLUMN


## The frame a door of `frames` frames shows at the open part `done` (0 to 1): the last at 1.
static func open_frame(done: float, frames: int) -> int:
	return clampi(int(done * float(frames)), 0, frames - 1)


## Gives `entry` (building row `row` of `snap`) its `Door` child, hidden, when its sheet has the
## door part of its side that the owner's faction has on the atlas.
func dress(
	world_sort: WorldSort, entry: BuildingLayer.Entry, snap: MatchSnapshot, row: int
) -> void:
	var facing: int = Buildings.facing(
		snap.map_cols, snap.map_rows, snap.pos_x[row], snap.pos_y[row], snap.map_symmetry
	)
	var part: StringName = part_for(facing)
	if part == &"" or not entry.sheet.has_part(part):
		return
	var base: int = world_sort.base_of(entry.sheet, part, BuildingLayer.NO_FRAME, entry.owner_id)
	var frames: int = world_sort.frame_count_at(base)
	if frames < 1:
		return
	var door: Door = Door.new()
	door.sprite = Sprite2D.new()
	door.sprite.name = DOOR_NODE
	world_sort.dress(door.sprite, entry.sheet, part)
	world_sort.show_base(door.sprite, base, 0)
	door.sprite.visible = false
	door.base = base
	door.frames = frames
	entry.node.add_child(door.sprite)
	entry.door = door
	doors.append(entry)


## Brings every shown door to match time `now_ms` (the published tick and `alpha`).
func play(world_sort: WorldSort, snap: MatchSnapshot, alpha: float, life: LifeSettings) -> void:
	var column: PackedInt32Array = exit_column(snap)
	var now_ms: float = LifeClock.ms(snap, alpha)
	var tick_ms: float = LifeClock.tick_ms(snap.tick)
	for entry: BuildingLayer.Entry in doors:
		if not entry.shown:
			continue  # An enemy's door off the seen tiles keeps what it showed.
		var door: Door = entry.door
		var row: int = entry.row
		var frame: int = HIDDEN
		var gate: int = column[row] if row < column.size() else 0
		var shut: bool = (
			snap.build_left[row] > 0
			or snap.offline_until[row] > snap.tick
			or entry.stage_shown >= BuildingDamage.KRITISK
		)
		if shut:
			_rest(door)
		elif gate > 0:
			door.span = maxi(door.span, gate)
			door.hold_from_ms = -1.0
			door.close_from_ms = -1.0
			var done: float = (float(door.span - gate) + alpha) / float(door.span)
			frame = open_frame(done, door.frames)
		elif door.span > 0 or door.hold_from_ms >= 0.0 or door.close_from_ms >= 0.0:
			frame = _after_open(
				door, _leaving_inside(snap, column, entry.tiles), tick_ms, now_ms, life
			)
		if frame != door.shown:
			_show(world_sort, door, frame)


func drop(entry: BuildingLayer.Entry) -> void:
	doors.erase(entry)


func clear() -> void:
	doors.clear()


## The frame of a door whose gate timer has run out: full open while a leaving unit is inside (up
## to the hold's cap), then closing from the tick the hold ended, then at rest.
func _after_open(
	door: Door, inside: bool, tick_ms: float, now_ms: float, life: LifeSettings
) -> int:
	if door.close_from_ms < 0.0:
		if door.hold_from_ms < 0.0:
			door.hold_from_ms = tick_ms
		var cap_ms: float = door.hold_from_ms + float(life.door_hold_max_ms)
		if inside and tick_ms < cap_ms:
			return door.frames - 1
		# The hold ends at this tick, or at its cap for a unit still inside.
		door.close_from_ms = cap_ms if inside else tick_ms
		door.span = 0  # A new opening while it closes takes its own timer.
	var closing: float = LifeClock.age_ms(now_ms, door.close_from_ms)
	var span: float = float(maxi(life.door_close_ms, 1))
	if closing >= span:
		_rest(door)
		return HIDDEN
	return open_frame(1.0 - closing / span, door.frames)


## Whether a leaving unit (a row with `exit_left` above 0 and a speed) stands inside `tiles`.
func _leaving_inside(snap: MatchSnapshot, column: PackedInt32Array, tiles: Rect2i) -> bool:
	var left: int = tiles.position.x * World.MILLI_PER_TILE
	var top: int = tiles.position.y * World.MILLI_PER_TILE
	var right: int = tiles.end.x * World.MILLI_PER_TILE
	var bottom: int = tiles.end.y * World.MILLI_PER_TILE
	var speeds: PackedInt32Array = snap.type_speed
	for row: int in mini(column.size(), snap.pos_x.size()):
		if column[row] <= 0 or speeds[snap.type_index[row]] <= 0:
			continue
		var x: int = snap.pos_x[row]
		var y: int = snap.pos_y[row]
		if x >= left and x < right and y >= top and y < bottom:
			return true
	return false


func _rest(door: Door) -> void:
	door.span = 0
	door.hold_from_ms = -1.0
	door.close_from_ms = -1.0


func _show(world_sort: WorldSort, door: Door, frame: int) -> void:
	if frame == HIDDEN:
		door.sprite.visible = false
	else:
		world_sort.show_base(door.sprite, door.base, frame)
		door.sprite.visible = true
	door.shown = frame
	writes += 1
