class_name RotorSpin
extends RefCounted
## The main rotors of the aircraft (row 209, `docs/plans/2026-12-15-spinning-rotors.md`): view
## only, never read by the sim (rule 1). `AirLayer` turns each rig's rotor frame (`ArtRotor`, the
## blades seen from straight above) at every hub of its sheet: the blades in a node scaled (1, 0.5)
## and turned by the blade angle plus 45 degrees match the dimetric frames exactly, at any angle.
## The speed eases to its target on match time (`LifeClock`), so a paused match stops the blades and
## a capture or a replay turns them the same way every run:
## - full speed (`rotor_full_rev_s`) in the air, idle (`rotor_idle_rev_s`) when parked on an own
##   airfield's pad (`parked`), never a full stop while it flies (the hull still hovers there);
## - a new rig starts at its target speed (a flyer first seen out of the fog or at a load is
##   already flying); after that the speed eases up per `rotor_spinup_ms` (0 to full) and down per
##   `rotor_spindown_ms` (full to 0, as full to idle when it parks), and a fall spins down to 0;
## - the blur disc under the blades follows the speed: 0 at idle, whole at full speed.
## `life.reduced` keeps the spin: it is cheap and a still rotor reads as a broken one.

const SQUASH: Vector2 = Vector2(1.0, 0.5)  ## The dimetric squash of the ground plane.
const PLAN_TURN: float = PI / 4.0  ## The plan frame's x axis is the model's +x: 45 degrees on.
## The frames of the `rotor` part (`ArtRotor.BLADES`, `ArtRotor.BLUR`).
const BLADES: int = 0
const BLUR: int = 1


## The speed (rev/s) after `elapsed_ms` of match time from `speed` towards `target`: up at the
## spin-up rate, down at the spin-down rate (each the full speed over its time; 0 ms jumps).
static func eased(speed: float, target: float, elapsed_ms: float, life: LifeSettings) -> float:
	var ramp_ms: int = life.rotor_spinup_ms if target > speed else life.rotor_spindown_ms
	if ramp_ms <= 0:
		return target
	var step: float = life.rotor_full_rev_s * elapsed_ms / float(ramp_ms)
	return move_toward(speed, target, step)


## The blade angle (radians, in [0, TAU)) after `elapsed_ms` at the average of the two speeds.
static func turned(angle: float, from_rev_s: float, to_rev_s: float, elapsed_ms: float) -> float:
	var revs: float = (from_rev_s + to_rev_s) * 0.5 * elapsed_ms / 1000.0
	return fposmod(angle + TAU * revs, TAU)


## The opacity of the blur disc at `speed`: 0 at idle or below, 1 at full speed.
static func blur_alpha(speed: float, life: LifeSettings) -> float:
	var span: float = life.rotor_full_rev_s - life.rotor_idle_rev_s
	if span <= 0.0:
		return 1.0 if speed >= life.rotor_full_rev_s else 0.0
	return clampf((speed - life.rotor_idle_rev_s) / span, 0.0, 1.0)


## The target speed of row `row`: idle when parked (`parked` with the airfield rows `fields`), full
## otherwise.
static func target_of(
	snap: MatchSnapshot, row: int, fields: PackedInt32Array, life: LifeSettings
) -> float:
	return life.rotor_idle_rev_s if parked(snap, row, fields) else life.rotor_full_rev_s


## The rows of `snap` whose type has pads (the airfields, whatever their state), ascending: what
## `parked` looks over. `AirLayer` keeps it from one change of the rows to the next.
static func airfields(snap: MatchSnapshot) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for row: int in snap.unit_id.size():
		var type: int = snap.type_index[row]
		if type >= 0 and type < snap.type_pads.size() and snap.type_pads[type] > 0:
			found.append(row)
	return found


## Whether flyer row `row` is parked: it is a high-air craft (low air, the drone squads, is never
## seated on a pad), it did not move in the tick and its ground point lies over
## the footprint of an airfield of its owner (of `fields`), as `Air` seats an idle aircraft on its
## pad there. The snapshot has no pad points (the sim's derived lists are not copied), so the
## footprint stands in for them. Integers only, no allocation.
@warning_ignore("integer_division")
static func parked(snap: MatchSnapshot, row: int, fields: PackedInt32Array) -> bool:
	var own: int = snap.type_index[row]
	if own < 0 or own >= snap.type_layer_bit.size():
		return false
	if snap.type_layer_bit[own] != World.Layer.AIR:
		return false
	var x: int = snap.pos_x[row]
	var y: int = snap.pos_y[row]
	if x != snap.prev_pos_x[row] or y != snap.prev_pos_y[row]:
		return false
	for field: int in fields:
		if field >= snap.owner.size() or snap.owner[field] != snap.owner[row]:
			continue
		var type: int = snap.type_index[field]
		var w: int = snap.type_foot_w[type] * World.MILLI_PER_TILE
		var h: int = snap.type_foot_h[type] * World.MILLI_PER_TILE
		# The footprint's corner, as `Buildings.footprint_origin` has it, in milli.
		var left: int = (snap.pos_x[field] - w / 2) / World.MILLI_PER_TILE * World.MILLI_PER_TILE
		var top: int = (snap.pos_y[field] - h / 2) / World.MILLI_PER_TILE * World.MILLI_PER_TILE
		if x >= left and y >= top and x < left + w and y < top + h:
			return true
	return false


## The degrees a rotor of `blades` blades turns between two frames at `fps` at `rev_s`, and the
## most it may before it strobes (half the spacing of its blades): the art lens's aliasing limit.
static func degrees_per_frame(rev_s: float, fps: float) -> float:
	return rev_s * 360.0 / fps


static func strobe_limit_degrees(blades: int) -> float:
	return 360.0 / float(maxi(blades, 1)) / 2.0
