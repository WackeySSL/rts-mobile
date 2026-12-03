class_name ProjectileTrail
extends RefCounted
## The smoke trail of the missiles (P884, plan `docs/plans/2026-12-01-projectile-look.md` section 2
## point 4): behind each drawn missile a soft, continuous ribbon of warm-grey puffs, each the late
## frames of the baked `smoke` flipbook (the FX page, the one texture of `ProjectileLayer`),
## growing and fading. `ProjectileLayer` hands `emit` the missile's nozzle (the point of P883's
## exhaust, with the arc's lift and tilt) in every frame it is drawn; `plan` then lists the puffs
## to paint and `paint` draws them into the layer's own `_draw`, before the bodies, in normal alpha
## blend: no texture, no item and no draw call of its own.
##
## One ring per projectile slot, `LifeSettings.proj_trail_points` puffs (`reduced`: half), in packed
## arrays sized by `ensure` from the snapshot's slot count, so nothing is made per frame. A puff is
## spawned each `proj_trail_gap_px` (`reduced`: twice that) the nozzle moves along its path, evenly
## spaced whatever the frame rate (a long move spawns several, at most a ring's worth), and none
## while it stands still. Each puff is born at match time and has the age its kind's
## `proj_trail_ms` allows; its fade is the larger of its age's share of that time and its rank's
## share of the ring (the newest 0, the oldest almost 1), so a fast missile's trail is still
## a ribbon that tails off, not one cut off at its end. A puff has a fog cell, the one of the
## ground under the nozzle where it was born, and a puff on a tile the local player does not see is
## not planned.
##
## The trail outlives the missile: `plan` runs over every slot with puffs, live or not, so the last
## puffs of a landed missile fade out over the trail time. A slot taken by a new projectile id
## keeps the ring as it is, so the old tail keeps fading (the new puffs overwrite the oldest first,
## so the ring never holds more than its points); what restarts is the emission: the new id's first
## puff is at its own first nozzle, never joined to where the old one ended. The same restart
## follows a missile that was hidden or unseen for `RESTART_MS`. View only; no clock but the match
## time handed in, and `LifeClock.pick` for the spin of a puff.

const STRIDE: int = 3  ## Floats per kind: its life in ms, a puff's width at birth and at the end.
const RESTART_MS: int = 150  ## A slot not emitting this long starts a new run at its next nozzle.
const FUTURE_MS: int = 100  ## A puff born this much later than now belongs to an older match.
const SPINS: int = 64  ## A puff is turned by one of this many steps of a turn, from its id.
const SMOKE: StringName = &"smoke"

var _names: Array[StringName] = []  ## The layer's kinds, in its order.
var _regions: Array[Rect2] = []  ## The strip's cells on the page, by flipbook frame.
var _fill: float = FxRegions.FILL[SMOKE]
var _table: PackedFloat32Array = PackedFloat32Array()
var _gap: float = 5.0
var _alpha: float = 0.5
var _tint: Color = Color.WHITE
var _first: int = 8
var _cap: int = 0  ## Points a ring has room for (the data's most seen so far).
var _use: int = 0  ## Points a ring holds now: `_cap`, or half of it under reduced effects.
var _slots: int = 0
var _top: int = 0  ## One past the highest slot that has puffs.
## Per slot: the projectile id emitting, the nozzle of the last puff, the match ms it last emitted,
## the next ring index, the puffs in the ring and a count for the spin.
var _id: PackedInt32Array = PackedInt32Array()
var _last: PackedVector2Array = PackedVector2Array()
var _seen: PackedInt32Array = PackedInt32Array()
var _head: PackedInt32Array = PackedInt32Array()
var _count: PackedInt32Array = PackedInt32Array()
var _serial: PackedInt32Array = PackedInt32Array()
## Per puff, at `slot * _cap + index`: its place (layer px), birth (match ms), fog cell, kind and
## spin.
var _at: PackedVector2Array = PackedVector2Array()
var _born: PackedInt32Array = PackedInt32Array()
var _cell: PackedInt32Array = PackedInt32Array()
var _kind: PackedByteArray = PackedByteArray()
var _spin: PackedByteArray = PackedByteArray()
## The plan: puff `i` is drawn at `_plan_at[i]` turned `_plan_turn[i]`, `_plan_side[i]` px of quad
## wide, of frame `_plan_frame[i]` at alpha `_plan_alpha[i]`; the oldest puff of a slot first.
var _planned: int = 0
var _drawn: int = 0
var _plan_at: PackedVector2Array = PackedVector2Array()
var _plan_turn: PackedFloat32Array = PackedFloat32Array()
var _plan_side: PackedFloat32Array = PackedFloat32Array()
var _plan_alpha: PackedFloat32Array = PackedFloat32Array()
var _plan_frame: PackedByteArray = PackedByteArray()


func _init(names: Array[StringName], page: FxPage) -> void:
	_names = names
	_table.resize(names.size() * STRIDE)
	for frame: int in FxRegions.FRAMES:
		_regions.append(page.frame_region(SMOKE, frame))


## Room for `slots` slots of `points` puffs (the layer's `_grow`, and `refresh` when the data asks
## for longer rings). A ring that changes size starts empty.
func ensure(slots: int, points: int) -> void:
	var stride_changed: bool = points > _cap
	_slots = maxi(_slots, slots)
	_cap = maxi(_cap, points)
	_id.resize(_slots)
	_last.resize(_slots)
	_seen.resize(_slots)
	_head.resize(_slots)
	_count.resize(_slots)
	_serial.resize(_slots)
	_at.resize(_slots * _cap)
	_born.resize(_slots * _cap)
	_cell.resize(_slots * _cap)
	_kind.resize(_slots * _cap)
	_spin.resize(_slots * _cap)
	_plan_at.resize(_slots * _cap)
	_plan_turn.resize(_slots * _cap)
	_plan_side.resize(_slots * _cap)
	_plan_alpha.resize(_slots * _cap)
	_plan_frame.resize(_slots * _cap)
	if stride_changed:
		_count.fill(0)
		_top = 0


## Reads the data for the kinds of `_init`. Allocates nothing once the
## rings have the size the data asks for.
func refresh(settings: LifeSettings) -> void:
	if settings.proj_trail_points > _cap:
		ensure(_slots, settings.proj_trail_points)
	for kind: int in _names.size():
		var span: Vector2 = settings.proj_trail_size.get(_names[kind], Vector2.ZERO)
		_table[kind * STRIDE] = float(settings.proj_trail_ms.get(_names[kind], 0))
		_table[kind * STRIDE + 1] = span.x
		_table[kind * STRIDE + 2] = span.y
	var points: int = maxi(settings.proj_trail_points, 1)
	_use = mini((points + 1) / 2 if settings.reduced else points, _cap)
	_gap = maxf(settings.proj_trail_gap_px, 1.0) * (2.0 if settings.reduced else 1.0)
	_alpha = settings.proj_trail_alpha
	_tint = settings.proj_trail_tint
	_first = clampi(settings.proj_trail_frame_from, 0, FxRegions.FRAMES - 1)


## Starts a frame's plan.
func begin() -> void:
	_planned = 0


## Whether kind `kind` has a trail (a life above 0 in the data).
func has_trail(kind: int) -> bool:
	return _use > 0 and _table[kind * STRIDE] > 0.0


## The missile of projectile `id` in slot `slot`, of kind `kind`, has its nozzle at `at` (layer px)
## at match time `now` ms, over fog cell `cell`: spawns the puffs the nozzle has moved for since its
## last one. A new id, or one not seen for `RESTART_MS`, starts with one puff at `at`.
func emit(slot: int, id: int, kind: int, at: Vector2, cell: int, now: int) -> void:
	if not has_trail(kind):
		return
	var fresh: bool = _id[slot] != id or now < _seen[slot] or now - _seen[slot] > RESTART_MS
	_seen[slot] = now
	if fresh:
		_id[slot] = id
		_serial[slot] = 0
		_last[slot] = at
		_write(slot, kind, at, cell, now)
		return
	var step: Vector2 = at - _last[slot]
	var length: float = step.length()
	if length < _gap:
		return
	var due: int = int(length / _gap)
	var from: Vector2 = _last[slot]
	var unit: Vector2 = step / length
	for index: int in mini(due, _use):
		_write(slot, kind, from + unit * (_gap * float(index + 1)), cell, now)
	# More than a ring's worth in one move (a jump): the rest is skipped, not caught up.
	_last[slot] = at if due > _use else from + unit * (_gap * float(due))


func _write(slot: int, kind: int, at: Vector2, cell: int, now: int) -> void:
	var head: int = _head[slot] % _use
	var index: int = slot * _cap + head
	_at[index] = at
	_born[index] = now
	_cell[index] = cell
	_kind[index] = kind
	_spin[index] = LifeClock.pick(_id[slot], _serial[slot], SPINS)
	_serial[slot] += 1
	_head[slot] = (head + 1) % _use
	_count[slot] = mini(_count[slot] + 1, _use)
	_top = maxi(_top, slot + 1)


## Plans the puffs to paint at match time `now` ms: drops the expired ones, fades and sizes the rest
## and, when `fogged`, leaves out those on a cell `visible` (the local player's counts from
## `visible_at`) does not see. Allocates nothing.
func plan(now: int, fogged: bool, visible: PackedInt32Array, visible_at: int) -> void:
	_planned = 0
	if _use == 0:
		return
	var top: int = 0
	var frames: int = FxRegions.FRAMES - _first
	for slot: int in _top:
		var alive: int = mini(_count[slot], _use)
		var head: int = _head[slot] % _use
		var base: int = slot * _cap
		while alive > 0:  # The oldest puff goes first: the ring is in birth order.
			var oldest: int = base + posmod(head - alive, _use)
			var age: int = now - _born[oldest]
			if float(age) >= _table[_kind[oldest] * STRIDE] or age < -FUTURE_MS:
				alive -= 1
			else:
				break
		_count[slot] = alive
		if alive == 0:
			continue
		top = slot + 1
		for step: int in alive:
			var rank: int = alive - 1 - step  # 0 is the newest.
			var index: int = base + posmod(head - 1 - rank, _use)
			if fogged and not _seen_by(visible, visible_at + _cell[index]):
				continue
			var row: int = _kind[index] * STRIDE
			var old: float = float(maxi(now - _born[index], 0))
			var share: float = maxf(old / _table[row], float(rank) / float(_use))
			if share >= 1.0:
				continue
			_plan_at[_planned] = _at[index]
			_plan_turn[_planned] = TAU * float(_spin[index]) / float(SPINS)
			_plan_side[_planned] = lerpf(_table[row + 1], _table[row + 2], share) / _fill
			_plan_alpha[_planned] = _alpha * (1.0 - share)
			_plan_frame[_planned] = _first + FxRegions.once_frame(share, frames)
			_planned += 1
	_top = top


func _seen_by(visible: PackedInt32Array, at: int) -> bool:
	return at >= 0 and at < visible.size() and visible[at] > 0


## Paints the plan into `item` from the page `page`, the oldest puff of a slot first. Leaves the
## item's transform turned by the last puff: the caller sets its own before its next draw.
## Allocates nothing.
func paint(item: CanvasItem, page: Texture2D) -> void:
	_drawn = 0
	for index: int in _planned:
		var wide: float = _plan_side[index]
		item.draw_set_transform(_plan_at[index], _plan_turn[index])
		item.draw_texture_rect_region(
			page,
			Rect2(-0.5 * wide, -0.5 * wide, wide, wide),
			_regions[_plan_frame[index]],
			Color(_tint.r, _tint.g, _tint.b, _plan_alpha[index])
		)
		_drawn += 1


## Puffs in the plan, and the ones the last `paint` drew.
func count() -> int:
	return _planned


func drawn() -> int:
	return _drawn


## Puffs ring `slot` holds (live or fading), at most `points()`.
func held(slot: int) -> int:
	return mini(_count[slot], _use)


## The most puffs a ring holds under the data now.
func points() -> int:
	return _use


func gap_px() -> float:
	return _gap


## Plan accessors for the tests: the place, the quad's side (px), the turn, the alpha and the page
## region of puff `index`.
func at(index: int) -> Vector2:
	return _plan_at[index]


func side(index: int) -> float:
	return _plan_side[index]


func turn(index: int) -> float:
	return _plan_turn[index]


func alpha(index: int) -> float:
	return _plan_alpha[index]


func region(index: int) -> Rect2:
	return _regions[_plan_frame[index]]
