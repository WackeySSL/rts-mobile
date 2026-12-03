class_name RepairFx
extends RefCounted
## What a `REPAIRED` record looks like (plan P281, STYLE.md "Repair effects"), planned and drawn by
## `AirFx` with its rings; no new draw call. By the repairer's type (`life.repair_looks`): `weld`
## (flickering white-blue cores in warm halos and JET streaks flying off) or `glow` (a medic's soft
## tinted halo, no symbol, ADR 0037 s6). Seen-only: the repaired unit's cell must be seen. Each pool
## is its own (`repair_*_slots`) and a burst that does not fit whole is dropped, so a mass repair
## never takes a combat slot. Match time only; allocates nothing after `read` (tables are made once
## a match).

enum Look { NONE, WELD, GLOW }
## The weld ring's styles: halo and core, each also dimmed, then a streak per direction.
enum WeldStyle { HALO, HALO_DIM, CORE, CORE_DIM, SPARK }
enum HealStyle { GLOW }
const LOOKS: Dictionary[StringName, int] = {&"weld": Look.WELD, &"glow": Look.GLOW}
const WELD_KINDS: Array[StringName] = [&"glow", &"glow", &"jet"]
const K_HALO: int = 0
const K_CORE: int = 1
const K_SPARK: int = 2
const MAX_DIRECTIONS: int = 8
const CORE_SEED: int = 255  ## The white-blue stop of `glow_tints`.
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


## Takes the pools' sizes and the looks of the styles from `life`. Allocates nothing once sized.
func read(life: LifeSettings) -> void:
	weld.size_to(life.repair_weld_slots)
	heal.size_to(life.repair_glow_slots)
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


## A new match: nothing of the last one stays, and the type table is made again.
func forget() -> void:
	weld.clear()
	heal.clear()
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
	follow_reduced(life.reduced)
	_sync_table(snap, life)
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.REPAIRED:
			_record(snap, at, life, view, local, reveal)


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
