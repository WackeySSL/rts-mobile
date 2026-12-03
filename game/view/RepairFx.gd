class_name RepairFx
extends RefCounted
## What a `REPAIRED` record looks like (plan P281, STYLE.md "Repair effects"), planned and drawn by
## `AirFx` with its rings; no new draw call. By the repairer's type (`life.repair_looks`): `weld`
## (flickering white-blue cores in warm halos and JET streaks flying off), `glow` (a medic's soft
## tinted halo, no symbol, ADR 0037 s6) or `drone` (the life atlas drone flies from the dock to the
## unit, hovers working it with a mint flicker, and flies back). Seen-only: the repaired unit's cell
## must be seen (a drone is also tested at every frame on the cell under it). Each pool is its own
## (`repair_*_slots`) and a burst that does not fit whole is dropped, so a mass repair never takes a
## combat slot. Match time only; allocates nothing after `read` (tables are made once a match).

enum Look { NONE, WELD, DRONE, GLOW }
## The weld ring's styles: halo and core, each also dimmed, then a streak per direction.
enum WeldStyle { HALO, HALO_DIM, CORE, CORE_DIM, SPARK }
enum HealStyle { GLOW, WORK }
const LOOKS: Dictionary[StringName, int] = {
	&"weld": Look.WELD, &"drone": Look.DRONE, &"glow": Look.GLOW
}
const WELD_KINDS: Array[StringName] = [&"glow", &"glow", &"jet"]
const K_HALO: int = 0
const K_CORE: int = 1
const K_SPARK: int = 2
const MAX_DIRECTIONS: int = 8
const CORE_SEED: int = 255  ## The white-blue stop of `glow_tints`.
const WORK_SEED: int = 128  ## The mint one.
## Salts of `LifeClock`, far from the other life layers'.
const SALT_JITTER: int = 0x80000000
const SALT_FLASH: int = 0x81000000
const SALT_SPARK_AT: int = 0x82000000
const SALT_SPARK_N: int = 0x83000000
const SALT_SPARK_DIR: int = 0x84000000

var weld: FxRing = FxRing.new()
var heal: FxRing = FxRing.new()
var _look_of: PackedByteArray = PackedByteArray()  ## Per type: its `Look`.
var _blend: PackedByteArray = PackedByteArray()  ## Per type: a medic's tint, 0 to 255.
var _table_serial: int = -1
var _table_life: LifeSettings = null
var _reduced: bool = false
# The drones: slot i flies from the dock (`_from`, milli-tiles) to the unit (`_to`).
var _cap: int = 0
var _n: int = 0
var _rep: PackedInt32Array = PackedInt32Array()
var _tgt: PackedInt32Array = PackedInt32Array()
var _from: PackedInt32Array = PackedInt32Array()
var _to: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat64Array = PackedFloat64Array()
var _hover_until: PackedFloat64Array = PackedFloat64Array()
# The plan of the frame, per drone quad: body and ground point (world px), rotor frame, alpha.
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
var _scale: float = 1.0
var _drawn: int = 0


func _init() -> void:
	weld.setup(WELD_KINDS, WeldStyle.SPARK + MAX_DIRECTIONS)
	weld.set_coded(K_HALO, FxShade.Mode.GLOW)
	weld.set_coded(K_CORE, FxShade.Mode.GLOW_TINT)
	weld.set_coded(K_SPARK, FxShade.Mode.JET)
	weld.set_pass(K_HALO, FxRing.GLOW)
	weld.set_pass(K_CORE, FxRing.GLOW)
	heal.setup([&"glow"], HealStyle.size())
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
	_scale = life.repair_drone_scale
	var base: float = float(LifeRegions.FIRST[&"glow"].size.x)
	var flash_ms: float = float(life.repair_weld_flash_ms)
	var halo: Vector2 = life.repair_weld_halo_px / base
	var core: Vector2 = life.repair_weld_core_px / base
	var dim: float = life.repair_weld_dim
	var h_a: float = life.repair_weld_halo_alpha
	var c_a: float = life.repair_weld_core_alpha
	weld.set_style(WeldStyle.HALO, K_HALO, flash_ms, 0.0, 0.0, halo, h_a, 0.0)
	weld.set_style(WeldStyle.HALO_DIM, K_HALO, flash_ms, 0.0, 0.0, halo, h_a * dim, 0.0)
	weld.set_style(WeldStyle.CORE, K_CORE, flash_ms, 0.0, 0.0, core, c_a, 0.0)
	weld.set_style(WeldStyle.CORE_DIM, K_CORE, flash_ms, 0.0, 0.0, core, c_a * dim, 0.0)
	for dir: int in mini(life.repair_spark_fly_px.size(), MAX_DIRECTIONS):
		var fly: Vector2 = life.repair_spark_fly_px[dir]
		var style: int = WeldStyle.SPARK + dir
		var grow: Vector2 = life.repair_spark_grow
		weld.set_style(
			style,
			K_SPARK,
			float(life.repair_spark_ms),
			-fly.y,
			fly.x,
			grow,
			life.repair_spark_alpha,
			0.0
		)
		weld.set_turn(style, true)
	var glow: Vector2 = life.repair_glow_px / base
	var g_a: float = life.repair_glow_alpha
	heal.set_style(HealStyle.GLOW, 0, float(life.repair_glow_ms), 0.0, 0.0, glow, g_a, 0.0)
	var work_ms: float = float(life.repair_work_ms)
	var work: Vector2 = life.repair_work_px / base
	heal.set_style(HealStyle.WORK, 0, work_ms, 0.0, 0.0, work, life.repair_work_alpha, 0.0)


## A new match: nothing of the last one stays, and the type table is made again.
func forget() -> void:
	weld.clear()
	heal.clear()
	_n = 0
	_quads = 0
	_table_serial = -1


## At the switch to reduced effects the halos, the streaks and the glow go once.
func follow_reduced(on: bool) -> void:
	if on and not _reduced:
		weld.compact(-1.0, K_HALO)
		weld.compact(-1.0, K_SPARK)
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


func drone_count() -> int:
	return _n


## Drone quads of the last plan: body and ground point (world px), rotor frame, alpha.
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


## The rotor frame of a drone at match time `now_ms`.
static func rotor_frame(now_ms: float, frame_ms: int, frames: int, phase: int) -> int:
	return (floori(now_ms / float(maxi(frame_ms, 1))) + phase) % maxi(frames, 1)


## How far from the dock a drone is (0 dock, 1 over the unit) at `now_ms`: out until `born+out_ms`,
## over the unit until `hover_until`, then back for `back_ms`, eased. -1 once gone.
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


## The frame's drone quads at `now_ms`: those whose cell is seen. Allocates nothing.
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


## Paints the planned drones into `item` from `atlas`: the shadows first (not under reduced), then
## the bodies. Allocates nothing.
func draw(item: CanvasItem, atlas: Texture2D) -> void:
	_drawn = 0
	if not _reduced:
		for index: int in _quads:
			var at: Vector2 = _q_ground[index] - _shadow_anchor * _scale
			var color: Color = Color(1.0, 1.0, 1.0, _q_alpha[index] * _shadow_alpha)
			item.draw_texture_rect_region(atlas, Rect2(at, _shadow.size * _scale), _shadow, color)
			_drawn += 1
	for index: int in _quads:
		var region: Rect2 = _frames[_q_frame[index]]
		var at: Vector2 = _q_body[index] - _body_anchor * _scale
		var color: Color = Color(1.0, 1.0, 1.0, _q_alpha[index])
		item.draw_texture_rect_region(atlas, Rect2(at, region.size * _scale), region, color)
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
	spot.y -= life.repair_lift_px
	if look == Look.DRONE:
		var dock: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		var dock_seen: bool = (
			reveal or FogLayer.is_seen(snap, local, snap.pos_x[row], snap.pos_y[row])
		)
		if (view.has_point(spot) or view.has_point(dock)) and (seen or dock_seen):
			_drone(snap, at, row, life, spot if seen else Vector2(INF, INF))
		return
	if not seen or not view.has_point(spot):
		return
	if look == Look.WELD:
		_weld(snap, events[at + 4], spot, life)
	elif look == Look.GLOW and not life.reduced and heal.capacity() > heal.count():
		heal.add(HealStyle.GLOW, spot, LifeClock.tick_ms(snap.tick), _blend[snap.type_index[row]])


# A weld burst on the repaired unit `target`: flashes (a halo and a core each; under reduced the
# cores only) and streaks, born over `repair_weld_ms`. All of it fits or none is drawn.
func _weld(snap: MatchSnapshot, target: int, spot: Vector2, life: LifeSettings) -> void:
	var flashes: int = maxi(life.repair_weld_flashes, 0)
	var dirs: int = clampi(life.repair_spark_fly_px.size(), 0, MAX_DIRECTIONS)
	var sparks: int = 0 if life.reduced or dirs == 0 else life.repair_spark_count.y
	if weld.capacity() - weld.count() < flashes * (1 if life.reduced else 2) + sparks:
		return
	var id: int = LifeClock.mix(target, snap.tick)
	var born: float = LifeClock.tick_ms(snap.tick)
	var span: int = maxi(life.repair_weld_ms, 1)
	for k: int in flashes:
		var at: Vector2 = spot + _jitter(id, k, life.repair_weld_jitter_px)
		var dim: int = LifeClock.pick(id, SALT_FLASH + k, 2)
		var when: float = born + float(k * span) / float(flashes)
		if not life.reduced:
			weld.add(WeldStyle.HALO + dim, at, when, 0)
		weld.add(WeldStyle.CORE + dim, at, when, CORE_SEED)
	if sparks == 0:
		return
	var count: int = life.repair_spark_count.x
	count += LifeClock.pick(id, SALT_SPARK_N, life.repair_spark_count.y - count + 1)
	var first: int = LifeClock.pick(id, SALT_SPARK_DIR, dirs)
	for k: int in count:
		var at: Vector2 = spot + _jitter(id, k + 8, life.repair_weld_jitter_px)
		var when: float = born + float(LifeClock.pick(id, SALT_SPARK_AT + k, span))
		weld.add(
			WeldStyle.SPARK + (first + k) % dirs, at, when, LifeClock.mix(id, SALT_SPARK_AT + k), 0
		)


# `LifeClock.pick` pairs as -1 to 1 in x and y, times `px`.
func _jitter(id: int, k: int, px: float) -> Vector2:
	var x: float = float(LifeClock.pick(id, SALT_JITTER + k, 2001)) / 1000.0 - 1.0
	var y: float = float(LifeClock.pick(id, SALT_JITTER + k + 32, 2001)) / 1000.0 - 1.0
	return Vector2(x, y) * px


# A record of a dock: its drone to that unit flies on (and hovers longer), or a new one leaves.
# `spot` is where the unit's mint flicker goes once the drone is over it (INF: the unit is unseen).
func _drone(snap: MatchSnapshot, at: int, row: int, life: LifeSettings, spot: Vector2) -> void:
	var events: PackedInt32Array = snap.events
	var now: float = LifeClock.tick_ms(snap.tick)
	var hold: float = float(maxi(life.repair_drone_hold_ms, life.repair_drone_out_ms))
	var delay: float = float(life.repair_drone_out_ms)
	for slot: int in _n:
		if _rep[slot] != events[at + 1] or _tgt[slot] != events[at + 4]:
			continue
		if now >= _hover_until[slot]:  # On its way back: it turns round where it is.
			var back: float = (now - _hover_until[slot]) / float(maxi(life.repair_drone_back_ms, 1))
			_born[slot] = now - (1.0 - clampf(back, 0.0, 1.0)) * float(life.repair_drone_out_ms)
		_to[slot * 2] = events[at + 2]
		_to[slot * 2 + 1] = events[at + 3]
		_hover_until[slot] = maxf(now + hold, _born[slot] + float(life.repair_drone_out_ms))
		_work(now, spot, life, maxf(_born[slot] + delay - now, 0.0))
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
	_work(now, spot, life, delay)


# The drone's mint flicker on the unit: `repair_work_flashes` over `repair_work_span_ms`.
func _work(now: float, spot: Vector2, life: LifeSettings, delay: float) -> void:
	var flashes: int = maxi(life.repair_work_flashes, 0)
	if life.reduced or spot.x == INF or heal.capacity() - heal.count() < flashes:
		return
	var span: float = float(life.repair_work_span_ms)
	for k: int in flashes:
		var when: float = now + delay + span * float(k) / float(maxi(flashes, 1))
		var at: Vector2 = spot + _jitter(int(now), k + 16, life.repair_weld_jitter_px)
		heal.add(HealStyle.WORK, at, when, WORK_SEED)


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
