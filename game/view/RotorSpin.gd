class_name RotorSpin
extends RefCounted
## The main rotors of the aircraft (row 209, `docs/plans/2026-12-15-spinning-rotors.md`): view
## only, never read by the sim (rule 1). `AirLayer` turns each rig's rotor frame (`ArtRotor`, the
## blades seen from straight above) at every hub of its sheet: the blades in a node scaled (1, 0.5)
## and turned by the blade angle plus 45 degrees match the dimetric frames exactly, at any angle.
## The speed eases to its target on match time (`LifeClock`), so a paused match stops the blades;
## each rotor starts at an angle picked from its unit id and hub, so rotors seldom turn in step:
## - full speed (`rotor_full_rev_s`) in the air; a craft that lands (`air_land_px` lists its type)
##   sets down on its home airfield's pad when `parked` (row 215, `settled`), and only once it is
##   down does its rotor spin down to 0 (`target`); a craft that does not land keeps full speed;
## - a new rig starts at its target speed (a flyer first seen out of the fog or at a load is
##   already flying, or already down); after that the speed eases up per `rotor_spinup_ms` (0 to
##   full; per `rotor_takeoff_ms` from the pad, beside the climb) and down per `rotor_spindown_ms`,
##   and a fall spins down to 0;
## - the blur disc under the blades follows the speed: 0 when still, whole at full speed.
## `life.reduced` keeps the spin: it is cheap and a still rotor reads as a broken one.

const SQUASH: Vector2 = Vector2(1.0, 0.5)  ## The dimetric squash of the ground plane.
const PLAN_TURN: float = PI / 4.0  ## The plan frame's x axis is the model's +x: 45 degrees on.
## The frames of the `rotor` part (`ArtRotor.BLADES`, `ArtRotor.BLUR`).
const BLADES: int = 0
const BLUR: int = 1


## The speed (rev/s) after `elapsed_ms` of match time from `speed` towards `target`: up at the
## spin-up rate (the take-off rate when `from_pad`), down at the spin-down rate (each the full speed
## over its time; 0 ms jumps).
static func eased(
	speed: float, target: float, elapsed_ms: float, life: LifeSettings, from_pad: bool = false
) -> float:
	var ramp_ms: int = life.rotor_spindown_ms
	if target > speed:
		ramp_ms = life.rotor_takeoff_ms if from_pad else life.rotor_spinup_ms
	if ramp_ms <= 0:
		return target
	var step: float = life.rotor_full_rev_s * elapsed_ms / float(ramp_ms)
	return move_toward(speed, target, step)


## The blade angle (radians, in [0, TAU)) after `elapsed_ms` at the average of the two speeds.
static func turned(angle: float, from_rev_s: float, to_rev_s: float, elapsed_ms: float) -> float:
	var revs: float = (from_rev_s + to_rev_s) * 0.5 * elapsed_ms / 1000.0
	return fposmod(angle + TAU * revs, TAU)


## The opacity of the blur disc at `speed`: 0 when still, 1 at full speed.
static func blur_alpha(speed: float, life: LifeSettings) -> float:
	if life.rotor_full_rev_s <= 0.0:
		return 0.0
	return clampf(speed / life.rotor_full_rev_s, 0.0, 1.0)


## The target speed of a craft `settle` down (0 in the air, 1 on the pad, `settled`): 0 once it is
## down on the pad it is parked on, full otherwise (landing, taking off, flying).
static func target(parked: bool, settle: float, life: LifeSettings) -> float:
	return 0.0 if parked and settle >= 1.0 else life.rotor_full_rev_s


## How far a landing craft is down after `elapsed_ms` of match time from `settle` (0 in the air, 1
## on the pad): parked, it sets down over `air_land_ms`; not parked, it rises over `air_takeoff_ms`
## from the tick the sim moves it, while its rotor spins up beside it (0 ms jumps).
static func settled(settle: float, parked: bool, elapsed_ms: float, life: LifeSettings) -> float:
	if parked:
		return move_toward(settle, 1.0, _share(elapsed_ms, life.air_land_ms))
	return move_toward(settle, 0.0, _share(elapsed_ms, life.air_takeoff_ms))


## The share of its hover a craft `settle` down stands above its pad: 1 in the air, 0 on the pad.
## Landing (`rising` false) eases at both ends (smoothstep), so it meets the pad gently; rising, it
## eases in (`air_takeoff_curve`, a power over 1), leaving the deck at once and climbing faster.
static func height(settle: float, rising: bool, life: LifeSettings) -> float:
	var t: float = clampf(settle, 0.0, 1.0)
	if rising:
		return pow(1.0 - t, maxf(life.air_takeoff_curve, 1.0))
	return 1.0 - smoothstep(0.0, 1.0, t)


## The `settle` at which a craft stands at `share` of its hover on the curve `rising` picks: where
## a turn from landing to take-off, or back, starts, so the hull never jumps.
static func settle_at(share: float, rising: bool, life: LifeSettings) -> float:
	var h: float = clampf(share, 0.0, 1.0)
	if rising:
		return 1.0 - pow(h, 1.0 / maxf(life.air_takeoff_curve, 1.0))
	return 0.5 - sin(asin(1.0 - 2.0 * (1.0 - h)) / 3.0)  # The inverse of smoothstep.


static func _share(elapsed_ms: float, span_ms: int) -> float:
	return 1.0 if span_ms <= 0 else elapsed_ms / float(span_ms)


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
## seated on a pad) with a home airfield (`home`, 0 for none), it did not move in the tick and its
## ground point lies over that airfield's footprint (of `fields`, built), as `Air` seats an idle
## aircraft on its home pad. The snapshot has no pad points (the sim's derived lists are not
## copied), so the footprint stands in for them. Integers only, no allocation.
@warning_ignore("integer_division")
static func parked(snap: MatchSnapshot, row: int, fields: PackedInt32Array) -> bool:
	var own: int = snap.type_index[row]
	if own < 0 or own >= snap.type_layer_bit.size():
		return false
	if snap.type_layer_bit[own] != World.Layer.AIR:
		return false
	var home: int = snap.home[row] if row < snap.home.size() else 0
	if home == 0:
		return false
	var x: int = snap.pos_x[row]
	var y: int = snap.pos_y[row]
	if x != snap.prev_pos_x[row] or y != snap.prev_pos_y[row]:
		return false
	for field: int in fields:
		if snap.unit_id[field] != home:
			continue
		if field < snap.build_left.size() and snap.build_left[field] > 0:
			return false
		var type: int = snap.type_index[field]
		var w: int = snap.type_foot_w[type] * World.MILLI_PER_TILE
		var h: int = snap.type_foot_h[type] * World.MILLI_PER_TILE
		# The footprint's corner, as `Buildings.footprint_origin` has it, in milli.
		var left: int = (snap.pos_x[field] - w / 2) / World.MILLI_PER_TILE * World.MILLI_PER_TILE
		var top: int = (snap.pos_y[field] - h / 2) / World.MILLI_PER_TILE * World.MILLI_PER_TILE
		if x >= left and y >= top and x < left + w and y < top + h:
			return true
	return false
