class_name ProjectileArc
extends RefCounted
## The climb and arc of the projectiles (P885b, plan `docs/plans/2026-12-01-projectile-look.md`
## section 2 point 5): how high above its ground path a shot is drawn, and how its body tilts.
## `ProjectileLayer` asks it per drawn slot; it keeps, per slot, what the layer saw when the
## projectile first appeared (ADR 0012's addendum of P885a: `proj_ticks` is the ticks STILL TO
## FLY, so the value at the launch tick is the whole flight, and the fraction flown at any later
## tick is `(total - ticks) / total`): the projectile id, the flight in ticks, the peak height and
## the climb share. A slot that was reused by a new id starts over; a slot the layer first met
## mid-flight (a frame it missed) is flat. The per-weapon table (profile numbers from
## `LifeSettings.proj_arc`, `proj_arc_height`, `proj_shadow`) is made by `refresh`. Everything is
## in packed arrays, so a frame creates no object. View code only: nothing here reaches the sim.

## Floats per weapon in the table: the height per px of range, its cap (px), the climb time (ms),
## the shadow's width (px) and alpha.
const STRIDE: int = 5

var _table: PackedFloat32Array = PackedFloat32Array()
var _weapons: int = 0
var _shadow_fade: float = 0.0
var _pitch: float = 0.0
var _pitch_max: float = 0.0
## Per slot: the projectile id it is for, its flight in ticks (0: flat), peak and climb share.
var _id: PackedInt32Array = PackedInt32Array()
var _total: PackedInt32Array = PackedInt32Array()
var _peak: PackedFloat32Array = PackedFloat32Array()
var _climb: PackedFloat32Array = PackedFloat32Array()


## Room for `slots` slots (the layer's `_grow`).
func ensure(slots: int) -> void:
	_id.resize(slots)
	_total.resize(slots)
	_peak.resize(slots)
	_climb.resize(slots)


## Room for `weapons` weapons in the table (the layer's `_grow_weapons`).
func ensure_weapons(weapons: int) -> void:
	_table.resize(weapons * STRIDE)


## Fills the per-weapon table from `settings` for the weapons of `snap`. A weapon
## with no profile has a cap of 0: flat, and no shadow. Allocates nothing.
func refresh(settings: LifeSettings, snap: MatchSnapshot) -> void:
	_weapons = snap.weapon_ids.size()
	_shadow_fade = settings.proj_shadow_fade
	_pitch = settings.proj_pitch
	_pitch_max = deg_to_rad(settings.proj_pitch_max)
	for weapon: int in _weapons:
		var profile: StringName = settings.proj_arc.get(snap.weapon_ids[weapon], &"")
		var rise: Vector3 = settings.proj_arc_height.get(profile, Vector3.ZERO)
		var shadow: Vector2 = settings.proj_shadow.get(profile, Vector2.ZERO)
		var at: int = weapon * STRIDE
		_table[at] = rise.x
		_table[at + 1] = rise.y
		_table[at + 2] = rise.z
		_table[at + 3] = shadow.x
		_table[at + 4] = shadow.y


## A projectile `id` of `weapon` is new in `slot` with `ticks` still to fly (its whole flight) over
## `range_px` screen px: records its flight, peak and climb share. A flight under 2 ticks has no
## arc (it is never drawn anyway), nor a weapon without a profile.
func launch(slot: int, id: int, weapon: int, ticks: int, range_px: float) -> void:
	_id[slot] = id
	_total[slot] = 0
	_peak[slot] = 0.0
	_climb[slot] = 0.0
	if weapon < 0 or weapon >= _weapons or ticks < 2:
		return
	var at: int = weapon * STRIDE
	var peak: float = minf(_table[at + 1], _table[at] * range_px)
	if peak <= 0.0:
		return
	_total[slot] = ticks
	_peak[slot] = peak
	if _table[at + 2] > 0.0:
		var seconds: float = _table[at + 2] / 1000.0
		_climb[slot] = minf(seconds * Sim.TICK_RATE / float(ticks), 0.5)


## Marks `slot` as holding `id` without having seen its launch: flat, until it is reused.
func adopt(slot: int, id: int) -> void:
	if _id[slot] != id:
		launch(slot, id, -1, 0, 0.0)


## Whether the projectile in `slot` has an arc.
func flies(slot: int) -> bool:
	return _total[slot] > 0


## The peak height of the arc in `slot`, px (0 when flat).
func peak(slot: int) -> float:
	return _peak[slot]


## The fraction of its flight the projectile in `slot` has flown with `ticks` left, `alpha` of the
## way into the tick (0 to 1; at the first tick drawn it runs from 1/total to 2/total).
func fraction(slot: int, ticks: int, alpha: float) -> float:
	var total: int = _total[slot]
	if total <= 0:
		return 0.0
	return clampf((float(total - ticks) - (1.0 - alpha)) / float(total), 0.0, 1.0)


## The share of the flight one tick is (1 / the flight in ticks; 0 when flat).
func tick_share(slot: int) -> float:
	return 1.0 / float(_total[slot]) if _total[slot] > 0 else 0.0


## The height in px of the slot's arc at flight fraction `t`.
func height(slot: int, t: float) -> float:
	return height_at(t, _peak[slot], _climb[slot])


## The rise per tick in px at fraction `t` (positive going up), a difference over one tick's span.
func rise_per_tick(slot: int, t: float) -> float:
	var step: float = 0.5 / float(maxi(_total[slot], 1))
	var from: float = maxf(t - step, 0.0)
	var to: float = minf(t + step, 1.0)
	if to <= from:
		return 0.0
	return (height(slot, to) - height(slot, from)) / (to - from) * 2.0 * step


## How far the body of a shot moving `flat` px a tick on the screen tilts, radians (negative is
## nose up on the screen): the turn of its velocity once it rises `rise` px a tick, scaled and
## capped by the data.
func tilt(flat: Vector2, rise: float) -> float:
	if rise == 0.0 or flat.length_squared() <= 0.0:
		return 0.0
	var turn: float = wrapf(atan2(flat.y - rise, flat.x) - atan2(flat.y, flat.x), -PI, PI)
	return clampf(turn * _pitch, -_pitch_max, _pitch_max)


## The shadow of a body `high` px up in the arc of `slot` (of `weapon`): (width px, alpha), both
## cut by up to `proj_shadow_fade` at the peak; (0, 0) for a weapon with no shadow.
func shadow(slot: int, weapon: int, high: float) -> Vector2:
	if weapon < 0 or weapon >= _weapons or _total[slot] <= 0:
		return Vector2.ZERO
	var at: int = weapon * STRIDE
	var share: float = 1.0 - _shadow_fade * clampf(high / maxf(_peak[slot], 0.001), 0.0, 1.0)
	return Vector2(_table[at + 3] * share, _table[at + 4] * share)


## The height at fraction `t` (0 to 1) of an arc with peak `peak` px. `climb` 0 is the lob, a
## parabola `4 * peak * t * (1 - t)` (0 at both ends, `peak` at the middle). Above 0 it is the
## missile's: a quarter-sine rise to `peak` over the first `climb` share of the flight, then a
## smoothstep down to 0 at impact, flat at the top and at the landing.
static func height_at(t: float, peak: float, climb: float) -> float:
	var at: float = clampf(t, 0.0, 1.0)
	if climb <= 0.0:
		return 4.0 * peak * at * (1.0 - at)
	if at < climb:
		return peak * sin(0.5 * PI * at / climb)
	var left: float = 1.0 - (at - climb) / (1.0 - climb)
	return peak * left * left * (3.0 - 2.0 * left)
