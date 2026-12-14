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
## per frame. The rows are scanned for leaving units once a tick, for all doors, and a door in its
## hold asks that list once a tick (plan P893a).
## A refinery's door part is its arm (P801, ADR 0060 sections 8 and 10: its sheet has a `dock`
## emitter): frame 0 is the folded arm and always shown, the frames between it and the last two
## swing it out, and the last two are the connected hose and the pump lamp. While `DockView` has a
## tanker docked at its bay the arm swings out over `life.arm_swing_ms`, then shows the connected
## hose and alternates the two last frames every `life.pump_frame_ms`; from the tick the tanker
## leaves it lifts back over `life.arm_swing_ms`. A site and KRITISK hide it, as a door; a blackout
## folds it (tankers still unload without power).

const DOOR: StringName = &"door"  ## The +y wall's door, for a building that faces SOUTH.
const DOOR_E: StringName = &"door_e"  ## The +x wall's door, for EAST.
const DOOR_NODE: StringName = &"Door"
const HIDDEN: int = -1  ## The frame of a door at rest: not drawn.
const ARM_FOLD: int = 0  ## An arm's folded frame, drawn at rest (P801).
const ARM_FIRST_SWING: int = 1  ## The first of the arm's swing frames.
## The arm's frames that are not swing frames: the fold, the connected hose and the pump lamp.
const ARM_FIXED_FRAMES: int = 3
const ARM_PUMP_FRAMES: int = 2  ## The last two frames, hose and lamp, alternate while pumping.

## The doors of the match: the entries that have one.
var doors: Array[BuildingLayer.Entry] = []
## The region writes and the shows and hides so far (`BuildingLayer.life_writes` adds them).
var writes: int = 0
## How many of `doors` are refinery arms, which `DockView` drives (the layer asks it only then).
var arms: int = 0
## The ground points (x, y pairs, milli-tiles) of the leaving units of tick `_leave_tick` of match
## `_leave_serial`, `_leave_count` of them: a row with `exit_left` above 0 and a speed.
var _leavers: PackedInt32Array = PackedInt32Array()
var _leave_count: int = 0
var _leave_tick: int = -1
var _leave_serial: int = -1


## One building's door: its sprite, frames and where its sequence is.
class Door:
	var sprite: Sprite2D = null
	var base: int = -1  ## Frame 0 in the atlas's region table.
	var frames: int = 1
	var shown: int = HIDDEN  ## The frame the sprite shows; HIDDEN while it is not drawn.
	var span: int = 0  ## The gate ticks of the opening under way (its largest timer); 0 shut.
	var hold_from_ms: float = -1.0  ## The match time the hold began; -1 none.
	var close_from_ms: float = -1.0  ## The match time the closing began; -1 none.
	var arm: bool = false  ## A refinery's arm (P801): folded at rest, driven by the dock.
	var inside: bool = false  ## Whether a leaving unit stood inside at `inside_tick` (P893a).
	var inside_tick: int = -1
	var inside_serial: int = -1


## The door part of a building facing `facing` (`Buildings.Facing`); empty for a hidden wall.
static func part_for(facing: int) -> StringName:
	if facing == Buildings.Facing.SOUTH:
		return DOOR
	if facing == Buildings.Facing.EAST:
		return DOOR_E
	return &""


## The `exit_left` column of `snap` (ADR 0060 section 2, P791): a producer's gate ticks left, a
## leaving unit's steps left. Empty on a snapshot built by hand, where every door stays at rest.
static func exit_column(snap: MatchSnapshot) -> PackedInt32Array:
	return snap.exit_left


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
	door.arm = entry.sheet.emitters.has(DockView.BAY_KIND)
	door.sprite.visible = door.arm  # The folded arm is always drawn; a door hides at rest.
	door.shown = 0 if door.arm else HIDDEN
	door.base = base
	door.frames = frames
	entry.node.add_child(door.sprite)
	entry.door = door
	doors.append(entry)
	arms += 1 if door.arm else 0


## Brings every shown door to match time `now_ms` (the published tick and `alpha`); `docks` says
## which bays have a tanker (null: every arm stays folded).
func play(
	world_sort: WorldSort,
	snap: MatchSnapshot,
	alpha: float,
	life: LifeSettings,
	docks: DockView = null
) -> void:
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
		var gone: bool = snap.build_left[row] > 0 or entry.stage_shown >= BuildingDamage.KRITISK
		var offline: bool = snap.offline_until[row] > snap.tick
		if door.arm:
			var busy: bool = docks != null and docks.bay_busy(snap.unit_id[row])
			frame = _arm_frame(door, gone, offline, busy, tick_ms, now_ms, life)
		elif gone or offline:
			_rest(door)
		elif gate > 0:
			door.span = maxi(door.span, gate)
			door.hold_from_ms = -1.0
			door.close_from_ms = -1.0
			var done: float = (float(door.span - gate) + alpha) / float(door.span)
			frame = open_frame(done, door.frames)
		elif door.span > 0 or door.hold_from_ms >= 0.0 or door.close_from_ms >= 0.0:
			frame = _after_open(
				door, _inside_now(door, snap, column, entry.tiles), tick_ms, now_ms, life
			)
		if frame != door.shown:
			_show(world_sort, door, frame)


func drop(entry: BuildingLayer.Entry) -> void:
	if doors.has(entry):
		arms -= 1 if entry.door.arm else 0
		doors.erase(entry)


func clear() -> void:
	doors.clear()
	arms = 0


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


## The frame of a refinery's arm: hidden on a site and at KRITISK (`gone`), folded in a blackout
## (`offline`: harvest has no power check, so tankers still unload, and an armless refinery reads
## wrong); while `busy` (a tanker docked) the swing out over `life.arm_swing_ms` from the tick the
## dock began, then the pump frames; after it, the lift back over `life.arm_swing_ms` from the tick
## the tanker left, then folded. An arm of fewer than `ARM_FIXED_FRAMES` frames stays folded.
func _arm_frame(
	door: Door,
	gone: bool,
	offline: bool,
	busy: bool,
	tick_ms: float,
	now_ms: float,
	life: LifeSettings
) -> int:
	if gone or offline:
		_rest(door)
		return HIDDEN if gone else ARM_FOLD
	if door.frames < ARM_FIXED_FRAMES:
		return ARM_FOLD
	var swing: float = float(maxi(life.arm_swing_ms, 1))
	var out: int = door.frames - ARM_FIXED_FRAMES  # The swing frames between the fold and hose.
	if busy:
		if door.hold_from_ms < 0.0:
			# A tanker that docks while the arm still lifts picks the swing up where the lift has
			# brought it, so the arm turns back without a jump (no 2, 1, 2).
			var back: float = 0.0
			if door.close_from_ms >= 0.0:
				back = swing - clampf(tick_ms - door.close_from_ms, 0.0, swing)
			door.hold_from_ms = tick_ms - back
			door.close_from_ms = -1.0
		var age: float = LifeClock.age_ms(now_ms, door.hold_from_ms)
		if age < swing and out > 0:
			return ARM_FIRST_SWING + mini(int(age / swing * float(out)), out - 1)
		var pump: int = maxi(int((age - swing) / float(maxi(life.pump_frame_ms, 1))), 0)
		return door.frames - ARM_PUMP_FRAMES + pump % ARM_PUMP_FRAMES
	if door.hold_from_ms >= 0.0:
		door.hold_from_ms = -1.0
		door.close_from_ms = tick_ms
	return _arm_lift(door, now_ms, swing, out)


## The arm lifting back from `close_from_ms` over `swing` ms, its swing frames backwards from the
## last (`out`), an equal share each, then folded; folded too when no lift runs.
func _arm_lift(door: Door, now_ms: float, swing: float, out: int) -> int:
	if door.close_from_ms < 0.0:
		return ARM_FOLD
	var lifting: float = LifeClock.age_ms(now_ms, door.close_from_ms)
	if lifting >= swing or out < 1:
		door.close_from_ms = -1.0
		return ARM_FOLD
	return out - mini(int(lifting / swing * float(out)), out - 1)


## Whether a leaving unit of `snap` stands inside `tiles`, the footprint of `door`: read once a tick
## per door from the tick's leavers, which are listed once a tick for all doors.
func _inside_now(door: Door, snap: MatchSnapshot, column: PackedInt32Array, tiles: Rect2i) -> bool:
	if door.inside_tick == snap.tick and door.inside_serial == snap.match_serial:
		return door.inside
	if _leave_tick != snap.tick or _leave_serial != snap.match_serial:
		_list_leavers(snap, column)
	door.inside_tick = snap.tick
	door.inside_serial = snap.match_serial
	door.inside = false
	var left: int = tiles.position.x * World.MILLI_PER_TILE
	var top: int = tiles.position.y * World.MILLI_PER_TILE
	var right: int = tiles.end.x * World.MILLI_PER_TILE
	var bottom: int = tiles.end.y * World.MILLI_PER_TILE
	for at: int in _leave_count:
		var x: int = _leavers[2 * at]
		var y: int = _leavers[2 * at + 1]
		if x >= left and x < right and y >= top and y < bottom:
			door.inside = true
			break
	return door.inside


## Lists the ground points of the leaving units of `snap` (`column` is its `exit_left`), in row
## order; the list grows with the rows and is never made smaller.
func _list_leavers(snap: MatchSnapshot, column: PackedInt32Array) -> void:
	_leave_tick = snap.tick
	_leave_serial = snap.match_serial
	_leave_count = 0
	var speeds: PackedInt32Array = snap.type_speed
	var types: PackedInt32Array = snap.type_index
	var xs: PackedInt32Array = snap.pos_x
	var ys: PackedInt32Array = snap.pos_y
	var rows: int = mini(column.size(), xs.size())
	if _leavers.size() < 2 * rows:
		_leavers.resize(2 * rows)
	for row: int in rows:
		if column[row] > 0 and speeds[types[row]] > 0:
			_leavers[2 * _leave_count] = xs[row]
			_leavers[2 * _leave_count + 1] = ys[row]
			_leave_count += 1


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
