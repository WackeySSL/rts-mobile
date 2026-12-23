class_name PuffFx
extends RefCounted
## The small short puffs of `AirFx` (ADR 0027 sections 3 and 8, plans P149 and P150): the muzzle
## smoke of a shot, the exhaust of a vehicle and the sparks of a construction site, into a ring
## of `life.puff_slots` (24) slots of their own, each puff living at most `MAX_LIFE_MS` of match
## time. Drawn in `AirFx`'s `_draw` with the clouds.
## A SHOT of a weapon that fires a projectile (`weapon_projectile_speed` above 0: a cannon,
## artillery or a rocket; the rifle is hitscan and has none) leaves a grey `puff` at the point where
## `EffectsLayer` draws the flash: the barrel's tip, `Muzzle.point` (P896). Like the flash it needs
## the shooter's tile seen. A shown vehicle with an
## `exhaust` point puffs `exhaust` from it, at the place its rig is drawn, in the tick it starts to
## drive (at least half a step in this tick, and not in the last), and, standing, every
## `puff_idle_ms` of its own (`LifeClock.pick` of its id, a function of the tick alone, so every
## device agrees). A puff
## outside the view rect `AirFx` passes is not born. `reduced` drops the smoke and the exhaust:
## nothing of them is born and they are taken out of the ring at once.
## A site (a building with `build_left` above 0 that `BuildingLayer.is_shown`: an own one, or an
## enemy one the player sees) throws a `spark` every `spark_ms` from a spot of its footprint, lifted
## `spark_lift_px`, the cycle and the spot by `LifeClock` of its id and the tick. Sparks tell the
## player something (a building is going up), so `reduced` keeps them. Nothing here reads a DIED
## record: a site that is cancelled or finished just stops, and the sparks alive live out. View
## only; allocates nothing after `read` and `build` (the table of the rows is made when the rows
## change).

enum Style { MUZZLE, EXHAUST, SPARK }
const KINDS: Array[StringName] = [&"puff", &"exhaust", &"spark"]
const K_PUFF: int = 0
const K_EXHAUST: int = 1
const K_SPARK: int = 2
## The emitter of a vehicle's sheet that the exhaust leaves from.
const EXHAUST_POINT: StringName = &"exhaust"
## A puff lives no longer than this (ADR 0027 section 3: the quota's bound).
const MAX_LIFE_MS: int = 500
## Salts of `LifeClock`, far from the other life layers' (RigLife 0x1.. to 0x4.., animations 0x5..,
## AirFx 0x6.., DamageFx and VehicleDamage 0x70.., HitFx 0x73.. to 0x75.., CollapseFx 0x76.. to
## 0x78..).
const SALT_LOOK: int = 0x7A000000
const SALT_EVERY: int = 0x7B000000
const SALT_PHASE: int = 0x7C000000
const SALT_SPARK_PHASE: int = 0x7D000000
const SALT_SPARK_SPOT: int = 0x7E000000
const SALT_SPARK_LOOK: int = 0x7F000000

var ring: FxRing = FxRing.new()
var rows: FxRows = FxRows.new()  ## The vehicles and the buildings: `AirFx`'s, synced before `emit`.
var cycles_made: int = 0  ## Idle cycles hashed so far, one for each new vehicle (a test's pin).
var _exhaust: PackedInt32Array = PackedInt32Array()  ## Per type: the sheet's exhaust emitter or -1.
var _sheets: Array[IsoSheetDef] = []
var _rows_version: int = -1
var _ids: PackedInt32Array = PackedInt32Array()  ## The unit ids of the rows `_moving` is for.
var _moving: PackedByteArray = PackedByteArray()  ## Per row: 1 when it walked in the last tick.
var _every: PackedInt32Array = PackedInt32Array()  ## Per row: ms between idle puffs, 0: none.
var _phase: PackedInt32Array = PackedInt32Array()  ## Per row: ms before its first idle puff.
var _idle_key: Vector2i = Vector2i(-1, -1)  ## The `puff_idle_ms` the two tables were made for.
var _reduced: bool = false


func _init() -> void:
	ring.setup(KINDS, Style.size())
	ring.set_pass(K_PUFF, FxRing.CLOUD)
	ring.set_flipbook(K_PUFF, &"smoke")  # P764: the muzzle puff is the baked smoke, a cell by age.
	ring.set_pass(K_EXHAUST, FxRing.CLOUD)  # The sparks keep the last pass, over the clouds.


## Forgets the rows and empties the ring: a new match.
func forget() -> void:
	ring.clear()
	_rows_version = -1
	_ids = PackedInt32Array()
	_moving = PackedByteArray()
	_every = PackedInt32Array()
	_phase = PackedInt32Array()


## The exhaust emitter of each type's sheet: a vehicle's (a sheet of 16 directions), -1 for a
## building, a squad and a type with no sheet.
func build(snap: MatchSnapshot, sort: WorldSort) -> void:
	_exhaust.clear()
	_sheets.clear()
	for type: int in snap.type_ids.size():
		var sheet: IsoSheetDef = sort.sheet(snap.type_ids[type])
		_sheets.append(sheet)
		var found: int = -1
		if (
			sheet != null
			and not WorldSort.is_rigless(snap, type)
			and not sheet.counts.is_empty()
			and sheet.counts[0] == UnitLayer.DIRECTIONS
		):
			found = sheet.emitters.find(String(EXHAUST_POINT))
		_exhaust.append(found)


## Whether a row of type `type` has an exhaust (after `build`).
func has_exhaust(type: int) -> bool:
	return _exhaust[type] >= 0


## Takes the ring's size and the looks of the three styles from `life`.
func read(life: LifeSettings) -> void:
	ring.size_to(life.puff_slots)
	ring.set_style(
		Style.MUZZLE,
		K_PUFF,
		float(clampi(life.muzzle_smoke_ms, 0, MAX_LIFE_MS)),
		life.muzzle_smoke_rise_px,
		life.muzzle_smoke_drift_px,
		ring.flip_grow(K_PUFF, life.muzzle_smoke_grow),
		life.muzzle_smoke_alpha,
		0.0
	)
	ring.set_style(
		Style.EXHAUST,
		K_EXHAUST,
		float(clampi(life.exhaust_ms, 0, MAX_LIFE_MS)),
		life.exhaust_rise_px,
		life.exhaust_drift_px,
		life.exhaust_grow,
		life.exhaust_alpha,
		0.0
	)
	ring.set_style(
		Style.SPARK,
		K_SPARK,
		float(clampi(life.spark_life_ms, 0, MAX_LIFE_MS)),
		life.spark_rise_px,
		0.0,
		life.spark_grow,
		life.spark_alpha,
		0.0
	)


## Takes the muzzle smoke and the exhaust out of the ring.
func drop_all() -> void:
	ring.compact(-1.0, K_PUFF)
	ring.compact(-1.0, K_EXHAUST)


## Tells whether reduced effects are on: at the switch to on the ring is emptied of what reduced
## drops, once. Nothing of it is born while it stays on, so there is nothing to drop again.
func follow_reduced(on: bool) -> void:
	if on and not _reduced:
		drop_all()
	_reduced = on


## One tick: the muzzle smoke of its SHOTs the player can see, the exhaust of the vehicles that
## started to drive or stand and are due and the sparks of the sites. The puffs that lived out give
## their slots back first.
func emit(
	snap: MatchSnapshot,
	life: LifeSettings,
	view: Rect2,
	buildings: BuildingLayer,
	units: UnitLayer,
	world_to_local: Transform2D,
	local: int,
	reveal: bool
) -> void:
	ring.compact(LifeClock.tick_ms(snap.tick))
	_sync_rows(snap, life)
	var reduced: bool = life.reduced
	follow_reduced(reduced)
	if units != null:  # Its rigs and headings follow this snapshot (a unit gone or new in this tick).
		units.sync_rows()
	var events: PackedInt32Array = snap.events
	var speeds: PackedInt32Array = snap.weapon_projectile_speed
	if not reduced and life.muzzle_smoke_ms > 0:
		for at: int in range(0, events.size(), World.EVENT_STRIDE):
			if events[at] != World.Event.SHOT:
				continue
			var weapon: int = events[at + 5]
			if weapon >= 0 and weapon < speeds.size() and speeds[weapon] > 0:
				_muzzle(snap, at, life, view, buildings, units, local, reveal)
	_drive(snap, life, view, units, world_to_local, reduced)
	_sites(snap, life, view, buildings)


# The smoke of the SHOT at `at`: at the flash's point, when the shooter's tile is seen.
func _muzzle(
	snap: MatchSnapshot,
	at: int,
	life: LifeSettings,
	view: Rect2,
	buildings: BuildingLayer,
	units: UnitLayer,
	local: int,
	reveal: bool
) -> void:
	var events: PackedInt32Array = snap.events
	if not reveal and not FogLayer.is_seen(snap, local, events[at + 2], events[at + 3]):
		return
	var weapon: int = events[at + 5]
	var sheet_px: float = 0.0
	var world_sort: WorldSort = null
	if buildings != null and buildings.world_sort != null:
		world_sort = buildings.world_sort
		sheet_px = world_sort.muzzle_px(weapon)
	var lift: float = SpriteLift.muzzle_lift_px(snap.weapon_ids, weapon, sheet_px)
	var row: int = snap.index_of(events[at + 1])
	var type_id: StringName = Muzzle.art_id(world_sort, snap, row)
	var relief: float = (
		float(world_sort.relief.lift_at(events[at + 2], events[at + 3]))
		if world_sort != null
		else 0.0
	)
	var spot: Vector2 = Muzzle.point(
		events[at + 2],
		events[at + 3],
		events[at + 6],
		events[at + 7],
		Muzzle.barrel(life, type_id, lift),
		Muzzle.mount_of(world_sort, units, snap, row),
		relief
	)
	if view.has_point(spot):
		ring.add(
			Style.MUZZLE,
			spot,
			LifeClock.tick_ms(snap.tick),
			LifeClock.mix(events[at + 1], SALT_LOOK + snap.tick)
		)


# The exhaust of every shown vehicle that started to drive in this tick or stands and is due. The
# rows' moving flags are kept up to date for every row with an exhaust point, whatever is shown.
func _drive(
	snap: MatchSnapshot,
	life: LifeSettings,
	view: Rect2,
	units: UnitLayer,
	world_to_local: Transform2D,
	reduced: bool
) -> void:
	var ids: PackedInt32Array = snap.unit_id
	var types: PackedInt32Array = snap.type_index
	var speeds: PackedInt32Array = snap.type_speed
	var pos_x: PackedInt32Array = snap.pos_x
	var pos_y: PackedInt32Array = snap.pos_y
	var prev_x: PackedInt32Array = snap.prev_pos_x
	var prev_y: PackedInt32Array = snap.prev_pos_y
	var tick: int = snap.tick
	var born: float = LifeClock.tick_ms(tick)
	var none: bool = reduced or life.exhaust_ms <= 0 or units == null
	for row: int in rows.walk(rows.exhaust):
		# Driving is UnitLayer's `walking` (P140b): at least half a step in the last tick. A creep
		# under half a step is neither driving nor a start. (A separation push is up to half a step
		# a tick or more and is not told apart: UnitLayer also needs an order, which is not read.)
		var dx: int = pos_x[row] - prev_x[row]
		var dy: int = pos_y[row] - prev_y[row]
		var walking: bool = false
		if dx != 0 or dy != 0:
			var speed: int = speeds[types[row]]
			walking = 4 * (dx * dx + dy * dy) >= speed * speed
		var was: int = _moving[row]
		_moving[row] = 1 if walking else 0
		if none or (walking and was == 1):
			continue
		if not walking:  # Standing: puffs when its own cycle turns over.
			var every: int = _every[row]
			if every <= 0 or not LifeClock.turned(tick, _phase[row], every):
				continue
		if not units.is_shown(row):
			continue
		var point: int = _exhaust[types[row]]
		var sheet: IsoSheetDef = _sheets[types[row]]
		var rig: Node2D = units.rig(row)
		var base: Vector2 = IsoProjection.ground_to_px(pos_x[row], pos_y[row])
		if rig != null:
			base = world_to_local * rig.global_position
		var dir: int = UnitLayer.frame_of(units.heading(row), sheet.counts[0])
		var spot: Vector2 = base + sheet.emitter_point(point, dir) * WorldSort.ART_SCALE
		if view.has_point(spot):
			ring.add(Style.EXHAUST, spot, born, LifeClock.mix(ids[row], SALT_LOOK + tick))


# A spark at each shown site whose cycle turned over, at a spot of its footprint.
func _sites(snap: MatchSnapshot, life: LifeSettings, view: Rect2, buildings: BuildingLayer) -> void:
	var every: int = life.spark_ms
	if every <= 0 or life.spark_life_ms <= 0 or buildings == null:
		return
	var tick: int = snap.tick
	var ids: PackedInt32Array = snap.unit_id
	var building: PackedInt32Array = snap.build_left
	var born: float = LifeClock.tick_ms(tick)
	for row: int in rows.walk(rows.buildings):
		if building[row] <= 0:
			continue
		var type: int = snap.type_index[row]
		var id: int = ids[row]
		var phase: int = LifeClock.pick(id, SALT_SPARK_PHASE, every)
		if not LifeClock.turned(tick, phase, every):
			continue
		if not buildings.is_shown(row):
			continue
		var look: int = LifeClock.mix(id, SALT_SPARK_LOOK + tick)
		var spot: Vector2 = (
			IsoProjection.ground_to_px(
				snap.pos_x[row] + _across(id, tick, SALT_SPARK_SPOT, snap.type_foot_w[type]),
				snap.pos_y[row] + _across(id, tick, SALT_SPARK_SPOT + 1, snap.type_foot_h[type])
			)
			- Vector2(0.0, life.spark_lift_px)
		)
		if view.has_point(spot):
			ring.add(Style.SPARK, spot, born, look)


# A milli-tile offset within a footprint `tiles` wide: -tiles/2 to tiles/2 of a tile, by hash.
func _across(id: int, tick: int, salt: int, tiles: int) -> int:
	return (LifeClock.pick(id, salt + tick * 2, 1001) - 500) * tiles


# Keeps the per-row tables aligned with the snapshot's rows: when the rows change (or the idle
# times do) each vehicle that is still there keeps its flag and its idle cycle, and a new one starts
# at 0 with a cycle of `puff_idle_ms.x` to `.y` ms and a phase of its own by `LifeClock.pick` of its
# id (an `x` of 0 or less: no idle puffs). A row with no exhaust keeps zeros. Allocates only then.
func _sync_rows(snap: MatchSnapshot, life: LifeSettings) -> void:
	var ids: PackedInt32Array = snap.unit_id
	var same_times: bool = life.puff_idle_ms == _idle_key
	if snap.rows_version == _rows_version and ids.size() == _moving.size() and same_times:
		return
	var went: PackedInt32Array = RowDrops.gone(_ids, ids)
	if same_times and _moving.size() == _ids.size() and not went.is_empty():
		for list: Variant in [_moving, _every, _phase]:
			RowDrops.cut(list, went)
		_ids = ids
		_rows_version = snap.rows_version
		return
	RowDrops.walks += 1
	var next: PackedByteArray = PackedByteArray()
	var every_of: PackedInt32Array = PackedInt32Array()
	var phase_of: PackedInt32Array = PackedInt32Array()
	next.resize(ids.size())
	every_of.resize(ids.size())
	phase_of.resize(ids.size())
	var low: int = life.puff_idle_ms.x
	var span: int = maxi(life.puff_idle_ms.y - low, 0) + 1
	for row: int in rows.walk(rows.exhaust):
		var id: int = ids[row]
		var old: int = _ids.bsearch(id)
		if old < _ids.size() and _ids[old] == id:
			next[row] = _moving[old]
			if same_times and _every[old] > 0:  # Its cycle is by its id: it keeps it.
				every_of[row] = _every[old]
				phase_of[row] = _phase[old]
				continue
		cycles_made += 1
		var every: int = low + LifeClock.pick(id, SALT_EVERY, span) if low > 0 else 0
		every_of[row] = every
		phase_of[row] = LifeClock.pick(id, SALT_PHASE, every)
	_every = every_of
	_phase = phase_of
	_idle_key = life.puff_idle_ms
	_moving = next
	_ids = ids  # An alias: published snapshots are never written, so it cannot change under us.
	_rows_version = snap.rows_version
