class_name RepairFx
extends RefCounted
## What a `REPAIRED` record looks like (plan P281, ADR 0037, STYLE.md), planned and drawn by
## `AirFx` with its other rings: no node, no new draw call (the hot light is painted into AirFx's
## FxUber item, the drones in its own item). The look is the repairer type's (`life.repair_looks`):
## - `weld` (the Weld Shed): a burst of hot flashes (the shader's GLOW, additive, born one after
##   the other and alternately dim, so the light flickers on match time) and a few `spark`s that
##   fly off, at the repaired unit.
## - `glow` (Patchers, Menders): one soft halo on the healed unit, the shader's tinted glow, the
##   tint from `life.repair_glow_blend` (warm gold to mint). No cross, no symbol (ADR 0037 s6).
## - `drone` (the Drone Dock): a drone of the life atlas flies from the dock to the unit, hovers
##   and bobs while records keep coming, and flies back; its two rotor frames alternate and a soft
##   shadow lies on the ground under it.
## Seen-only: a record draws when the repaired unit's cell is seen by the local player (or
## `reveal`), and a drone only while the cell under it is seen, tested every frame. Quotas: the
## weld ring and the glow ring have `repair_weld_slots` and `repair_glow_slots` puffs and the
## drones `repair_drone_slots` slots, all their own, and a burst that does not fit whole is
## dropped (nothing live is overwritten), so a mass repair cannot take a slot of a combat ring.
## Match time only; allocates nothing after `read` and `forget` (the type table is made once a
## match). View only.

enum Look { NONE, WELD, DRONE, GLOW }
## The weld ring's styles: a flash, a dim flash, then a spark per direction (`SPARK + direction`).
enum WeldStyle { FLASH, FLASH_DIM, SPARK }
const LOOKS: Dictionary[StringName, int] = {
	&"weld": Look.WELD, &"drone": Look.DRONE, &"glow": Look.GLOW
}
const WELD_KINDS: Array[StringName] = [&"glow", &"spark"]
const K_FLASH: int = 0
const K_SPARK: int = 1
const HEAL_KINDS: Array[StringName] = [&"glow"]
const MAX_DIRECTIONS: int = 5
## Salts of `LifeClock`, far from the other life layers' (up to 0x7F.. in PuffFx, AirFx 0x6..).
const SALT_JITTER: int = 0x80000000
const SALT_FLASH: int = 0x81000000
const SALT_SPARK_AT: int = 0x82000000
const SALT_SPARK_N: int = 0x83000000
const SALT_SPARK_DIR: int = 0x84000000
const SALT_DRONE: int = 0x85000000

var weld: FxRing = FxRing.new()
var heal: FxRing = FxRing.new()
var _look_of: PackedByteArray = PackedByteArray()  ## Per type: its `Look`.
var _blend: PackedByteArray = PackedByteArray()  ## Per type: the glow's tint, 0 to 255.
var _table_serial: int = -1
var _table_life: LifeSettings = null
var _reduced: bool = false
# The drones: slot i flies from the dock (`from`, milli-tiles) to the unit (`to`).
var _cap: int = 0
var _n: int = 0
var _rep: PackedInt32Array = PackedInt32Array()
var _tgt: PackedInt32Array = PackedInt32Array()
var _from: PackedInt32Array = PackedInt32Array()  ## x, y per slot.
var _to: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat64Array = PackedFloat64Array()
var _hover_until: PackedFloat64Array = PackedFloat64Array()
# The plan of the frame: per drone quad the body and ground points (world px), frame and alpha.
var _quads: int = 0
var _q_body: PackedVector2Array = PackedVector2Array()
var _q_ground: PackedVector2Array = PackedVector2Array()
var _q_frame: PackedByteArray = PackedByteArray()
var _q_alpha: PackedFloat32Array = PackedFloat32Array()
var _frames: Array[Rect2] = []
var _shadow: Rect2 = Rect2()
var _body_anchor: Vector2 = LifeRegions.ANCHOR[&"drone"]
var _shadow_anchor: Vector2 = LifeRegions.ANCHOR[&"drone_shadow"]
var _shadow_alpha: float = 0.0
var _drawn: int = 0


func _init() -> void:
	weld.setup(WELD_KINDS, WeldStyle.SPARK + MAX_DIRECTIONS)
	weld.set_coded(K_FLASH, FxShade.Mode.GLOW)
	weld.set_pass(K_FLASH, FxRing.GLOW)
	heal.setup(HEAL_KINDS, 1)
	heal.set_coded(0, FxShade.Mode.GLOW_TINT)
	heal.set_pass(0, FxRing.GLOW)
	var page: FxPage = FxPage.shared()
	for frame: int in LifeRegions.FRAMES[&"drone"]:
		_frames.append(page.life_region(&"drone", frame))
	_shadow = page.life_region(&"drone_shadow", 0)


## Takes the pools' sizes and the looks of the styles from `life`. Allocates nothing once sized.
func read(life: LifeSettings) -> void:
	weld.size_to(life.repair_weld_slots)
	heal.size_to(life.repair_glow_slots)
	_size_drones(maxi(life.repair_drone_slots, 0))
	_shadow_alpha = life.repair_drone_shadow_alpha
	var base: float = float(LifeRegions.FIRST[&"glow"].size.x)
	var flash: Vector2 = life.repair_weld_flash_px / base
	var flash_ms: float = float(life.repair_weld_flash_ms)
	weld.set_style(
		WeldStyle.FLASH, K_FLASH, flash_ms, 0.0, 0.0, flash, life.repair_weld_flash_alpha, 0.0
	)
	weld.set_style(
		WeldStyle.FLASH_DIM,
		K_FLASH,
		flash_ms,
		0.0,
		0.0,
		flash,
		life.repair_weld_flash_alpha * life.repair_weld_dim,
		0.0
	)
	for dir: int in mini(life.repair_spark_fly_px.size(), MAX_DIRECTIONS):
		var fly: Vector2 = life.repair_spark_fly_px[dir]
		weld.set_style(
			WeldStyle.SPARK + dir,
			K_SPARK,
			float(life.repair_spark_ms),
			fly.y,
			fly.x,
			Vector2.ONE,
			life.repair_spark_alpha,
			0.0
		)
	heal.set_style(
		0,
		0,
		float(life.repair_glow_ms),
		0.0,
		0.0,
		life.repair_glow_px / base,
		life.repair_glow_alpha,
		0.0
	)


## A new match: nothing of the last one stays, and the type table is made again.
func forget() -> void:
	weld.clear()
	heal.clear()
	_n = 0
	_quads = 0
	_table_serial = -1


## Tells whether reduced effects are on. At the switch to on the flashes and the glow are taken out
## of the rings once (reduced draws sparks and the drone only); nothing of them is born after.
func follow_reduced(on: bool) -> void:
	if on and not _reduced:
		weld.compact(-1.0, K_FLASH)
		heal.clear()
	_reduced = on


## One tick's records. The effects that lived out give their slots back first.
func emit(snap: MatchSnapshot, life: LifeSettings, view: Rect2, local: int, reveal: bool) -> void:
	var now: float = LifeClock.tick_ms(snap.tick)
	weld.compact(now)
	heal.compact(now)
	_compact_drones(now, life)
	follow_reduced(life.reduced)
	_sync_table(snap, life)
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.REPAIRED:
			_record(snap, at, life, view, local, reveal)


## Drones alive (flying out, hovering or back).
func drone_count() -> int:
	return _n


## Drone quads of the last plan, and the box, frame and alpha of one: the body (world px) and its
## ground point.
func quad_count() -> int:
	return _quads


func quad_body(index: int) -> Vector2:
	return _q_body[index]


func quad_ground(index: int) -> Vector2:
	return _q_ground[index]


func quad_frame(index: int) -> int:
	return _q_frame[index]


func quad_alpha(index: int) -> float:
	return _q_alpha[index]


## Quads the last `draw` painted (the shadows and the bodies).
func drawn() -> int:
	return _drawn


## The rotor frame of a drone at match time `now_ms`: a function of the time alone.
static func rotor_frame(now_ms: float, frame_ms: int, frames: int, phase: int) -> int:
	return (floori(now_ms / float(maxi(frame_ms, 1))) + phase) % maxi(frames, 1)


## How far from the dock a drone is (0 at the dock, 1 over the unit) at `now_ms`: out until
## `born + out_ms`, over the unit until `hover_until`, then back for `back_ms`, eased. -1 once gone.
static func progress(
	now_ms: float, born: float, hover_until: float, out_ms: int, back_ms: int
) -> float:
	var out_age: float = now_ms - born
	if out_age < float(out_ms):
		return smoothstep(0.0, 1.0, out_age / float(maxi(out_ms, 1)))
	if now_ms < hover_until:
		return 1.0
	var gone: float = (now_ms - hover_until) / float(maxi(back_ms, 1))
	if gone >= 1.0:
		return -1.0
	return 1.0 - smoothstep(0.0, 1.0, gone)


## The frame's drone quads at match time `now_ms`: those whose cell is seen. Allocates nothing.
func plan(now_ms: float, snap: MatchSnapshot, life: LifeSettings, local: int, reveal: bool) -> void:
	_quads = 0
	var fade: float = float(maxi(life.repair_drone_fade_ms, 1))
	for slot: int in _n:
		var p: float = progress(
			now_ms,
			_born[slot],
			_hover_until[slot],
			life.repair_drone_out_ms,
			life.repair_drone_back_ms
		)
		if p < 0.0:
			continue
		var x: int = _from[slot * 2] + roundi(float(_to[slot * 2] - _from[slot * 2]) * p)
		var y: int = (
			_from[slot * 2 + 1] + roundi(float(_to[slot * 2 + 1] - _from[slot * 2 + 1]) * p)
		)
		if not reveal and not FogLayer.is_seen(snap, local, x, y):
			continue
		var lift: float = lerpf(life.repair_drone_dock_lift_px, life.repair_drone_lift_px, p)
		var frame: int = 0
		if not life.reduced:
			if p >= 1.0 and life.repair_drone_bob_ms > 0:
				var turn: float = now_ms / float(life.repair_drone_bob_ms) + float(_rep[slot] & 7)
				lift += life.repair_drone_bob_px * sin(TAU * turn)
			frame = rotor_frame(now_ms, life.repair_drone_frame_ms, _frames.size(), _rep[slot])
		var end: float = _hover_until[slot] + float(life.repair_drone_back_ms)
		var ground: Vector2 = IsoProjection.ground_to_px(x, y)
		_q_ground[_quads] = ground
		_q_body[_quads] = ground - Vector2(0.0, lift)
		_q_frame[_quads] = frame
		_q_alpha[_quads] = clampf(
			minf((now_ms - _born[slot]) / fade, (end - now_ms) / fade), 0.0, 1.0
		)
		_quads += 1


## Paints the planned drones into `item` from `atlas`: every shadow first, then the bodies (reduced:
## no shadow). Allocates nothing.
func draw(item: CanvasItem, atlas: Texture2D) -> void:
	_drawn = 0
	if not _reduced:
		for index: int in _quads:
			var at: Vector2 = _q_ground[index] - _shadow_anchor
			var color: Color = Color(1.0, 1.0, 1.0, _q_alpha[index] * _shadow_alpha)
			item.draw_texture_rect_region(atlas, Rect2(at, _shadow.size), _shadow, color)
			_drawn += 1
	for index: int in _quads:
		var region: Rect2 = _frames[_q_frame[index]]
		var at: Vector2 = _q_body[index] - _body_anchor
		var color: Color = Color(1.0, 1.0, 1.0, _q_alpha[index])
		item.draw_texture_rect_region(atlas, Rect2(at, region.size), region, color)
		_drawn += 1


func _size_drones(want: int) -> void:
	if want == _cap:
		return
	_cap = want
	_n = 0
	_rep.resize(want)
	_tgt.resize(want)
	_from.resize(want * 2)
	_to.resize(want * 2)
	_born.resize(want)
	_hover_until.resize(want)
	_q_body.resize(want)
	_q_ground.resize(want)
	_q_frame.resize(want)
	_q_alpha.resize(want)


# The tables of each type's look and tint, once a match (and when the settings change).
func _sync_table(snap: MatchSnapshot, life: LifeSettings) -> void:
	if _table_serial == snap.match_serial and _table_life == life:
		return
	_table_serial = snap.match_serial
	_table_life = life
	_look_of.resize(snap.type_ids.size())
	_blend.resize(snap.type_ids.size())
	for type: int in snap.type_ids.size():
		var id: StringName = snap.type_ids[type]
		_look_of[type] = LOOKS.get(life.repair_looks.get(id, &""), Look.NONE)
		_blend[type] = roundi(clampf(life.repair_glow_blend.get(id, 0.0), 0.0, 1.0) * 255.0)


# The record at `at`: `[REPAIRED, repairer id, x, y, repaired id, owner, hp gained, 0]`.
func _record(
	snap: MatchSnapshot, at: int, life: LifeSettings, view: Rect2, local: int, reveal: bool
) -> void:
	var events: PackedInt32Array = snap.events
	var row: int = snap.index_of(events[at + 1])
	if row < 0 or snap.type_index[row] >= _look_of.size():
		return
	var look: int = _look_of[snap.type_index[row]]
	var x: int = events[at + 2]
	var y: int = events[at + 3]
	var seen: bool = reveal or FogLayer.is_seen(snap, local, x, y)
	var spot: Vector2 = IsoProjection.ground_to_px(x, y)
	if look == Look.DRONE:
		var dock: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		if view.has_point(spot) or view.has_point(dock):
			var dock_seen: bool = (
				reveal or FogLayer.is_seen(snap, local, snap.pos_x[row], snap.pos_y[row])
			)
			if seen or dock_seen:
				_drone(snap, at, row, life)
		return
	if not seen or not view.has_point(spot):
		return
	spot.y -= life.repair_lift_px
	if look == Look.WELD:
		_weld(snap, events[at + 4], spot, life)
	elif look == Look.GLOW and not life.reduced:
		if heal.capacity() - heal.count() > 0:
			heal.add(0, spot, LifeClock.tick_ms(snap.tick), _blend[snap.type_index[row]])


# A weld burst of the repaired unit `target`: flashes (not under reduced) and sparks, born over
# `repair_weld_ms`. It needs room for all of it, or it is dropped.
func _weld(snap: MatchSnapshot, target: int, spot: Vector2, life: LifeSettings) -> void:
	var flashes: int = 0 if life.reduced else maxi(life.repair_weld_flashes, 0)
	var sparks: int = life.repair_spark_count.y
	var dirs: int = clampi(life.repair_spark_fly_px.size(), 0, MAX_DIRECTIONS)
	if dirs == 0:
		sparks = 0
	if weld.capacity() - weld.count() < flashes + sparks:
		return
	var id: int = LifeClock.mix(target, snap.tick)
	var born: float = LifeClock.tick_ms(snap.tick)
	var span: int = maxi(life.repair_weld_ms, 1)
	for k: int in flashes:
		var at: Vector2 = spot + _jitter(id, k, life.repair_weld_jitter_px)
		var style: int = WeldStyle.FLASH_DIM if LifeClock.pick(id, SALT_FLASH + k, 2) == 1 else 0
		weld.add(
			style, at, born + float(k * span) / float(flashes), LifeClock.mix(id, SALT_FLASH + k)
		)
	if sparks == 0:
		return
	var count: int = life.repair_spark_count.x
	count += LifeClock.pick(id, SALT_SPARK_N, life.repair_spark_count.y - count + 1)
	var first: int = LifeClock.pick(id, SALT_SPARK_DIR, dirs)
	for k: int in count:
		var at: Vector2 = spot + _jitter(id, k + 8, life.repair_weld_jitter_px)
		var when: float = born + float(LifeClock.pick(id, SALT_SPARK_AT + k, span))
		weld.add(
			WeldStyle.SPARK + (first + k) % dirs, at, when, LifeClock.mix(id, SALT_SPARK_AT + k)
		)


# `LifeClock.pick` pairs as -1 to 1 in x and y, times `px`.
func _jitter(id: int, k: int, px: float) -> Vector2:
	var x: float = float(LifeClock.pick(id, SALT_JITTER + k, 2001)) / 1000.0 - 1.0
	var y: float = float(LifeClock.pick(id, SALT_JITTER + k + 32, 2001)) / 1000.0 - 1.0
	return Vector2(x, y) * px


# A record of a dock: its drone to that unit flies on (and hovers longer), or a new one leaves.
func _drone(snap: MatchSnapshot, at: int, row: int, life: LifeSettings) -> void:
	var events: PackedInt32Array = snap.events
	var now: float = LifeClock.tick_ms(snap.tick)
	var hold: float = float(maxi(life.repair_drone_hold_ms, life.repair_drone_out_ms))
	for slot: int in _n:
		if _rep[slot] != events[at + 1] or _tgt[slot] != events[at + 4]:
			continue
		if now >= _hover_until[slot]:  # On its way back: it turns round where it is.
			var back: float = (now - _hover_until[slot]) / float(maxi(life.repair_drone_back_ms, 1))
			var here: float = 1.0 - clampf(back, 0.0, 1.0)
			_born[slot] = now - here * float(life.repair_drone_out_ms)
		_to[slot * 2] = events[at + 2]
		_to[slot * 2 + 1] = events[at + 3]
		_hover_until[slot] = maxf(now + hold, _born[slot] + float(life.repair_drone_out_ms))
		return
	if _n >= _cap:
		return
	_rep[_n] = events[at + 1]
	_tgt[_n] = events[at + 4]
	_from[_n * 2] = snap.pos_x[row]
	_from[_n * 2 + 1] = snap.pos_y[row]
	_to[_n * 2] = events[at + 2]
	_to[_n * 2 + 1] = events[at + 3]
	_born[_n] = now
	_hover_until[_n] = now + hold
	_n += 1


# Frees the drones that are back by `now`: the last takes the freed slot.
func _compact_drones(now: float, life: LifeSettings) -> void:
	var slot: int = 0
	while slot < _n:
		if now < _hover_until[slot] + float(life.repair_drone_back_ms):
			slot += 1
			continue
		_n -= 1
		if slot != _n:
			_rep[slot] = _rep[_n]
			_tgt[slot] = _tgt[_n]
			_from[slot * 2] = _from[_n * 2]
			_from[slot * 2 + 1] = _from[_n * 2 + 1]
			_to[slot * 2] = _to[_n * 2]
			_to[slot * 2 + 1] = _to[_n * 2 + 1]
			_born[slot] = _born[_n]
			_hover_until[slot] = _hover_until[_n]
