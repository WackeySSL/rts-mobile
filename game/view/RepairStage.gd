class_name RepairStage
extends Node2D
## One live demo of a repair effect for the Life page of the art gallery (plan P281): the real
## `AirFx` (its rings, its FxUber item, its drone draw) and the real `RepairFx` planner, fed the
## `REPAIRED` records a repairer of the look `look` would write once a second, on a stand-in
## vehicle (a dark box: the units' art is not this page's). A demo clock of its own (the gallery has
## no match) steps whole ticks and gives `AirFx` the fraction through a runner that only says it.
## `look` is `weld`, `drone`, `glow_warm` (Patchers) or `glow_mint` (Menders). A drone gets records
## for three seconds, then none for five, so it flies out, hovers and returns. View only.

const DEFAULT_LIFE: LifeSettings = preload("res://data/life_settings.tres")
const TYPES: Dictionary[StringName, StringName] = {
	&"weld": &"fossil_weld_shed",
	&"drone": &"renew_drone_dock",
	&"glow_warm": &"fossil_patchers",
	&"glow_mint": &"renew_menders",
}
const VIEW: Rect2 = Rect2(-4000.0, -4000.0, 8000.0, 8000.0)
const REPAIRER_ID: int = 1
const UNIT_ID: int = 2
const PERIOD_TICKS: int = 15  ## The shipped repairers' `repair_period_ticks`.
const DRONE_ACTIVE_TICKS: int = 45
const DRONE_CYCLE_TICKS: int = 120
## Where the repairer stands against the unit, in world px (a dock is a building to the left).
const REPAIRER_PX: Vector2 = Vector2(-120.0, -14.0)
const BOX_COLOR: Color = Color(0.22, 0.25, 0.22)
const BOX_TOP: Color = Color(0.36, 0.4, 0.34)

var look: StringName = &"weld"
var life: LifeSettings = DEFAULT_LIFE.duplicate() as LifeSettings

var _runner: StageRunner = null
var _snap: MatchSnapshot = MatchSnapshot.new()
var _air: AirFx = null
var _ms: float = 0.0
var _tick: int = -1


## `MatchRunner.alpha()` as the stage says it.
class StageRunner:
	extends MatchRunner
	var fraction: float = 0.0

	func alpha() -> float:
		return fraction


func _ready() -> void:
	_runner = StageRunner.new()
	_runner.snapshot = _snap
	_snap.type_ids = [TYPES[look]] as Array[StringName]
	_snap.type_index = PackedInt32Array([0])
	_snap.unit_id = PackedInt32Array([REPAIRER_ID])
	var at: Vector2i = IsoProjection.px_to_ground(REPAIRER_PX if _has_building() else Vector2.ZERO)
	_snap.pos_x = PackedInt32Array([at.x])
	_snap.pos_y = PackedInt32Array([at.y])
	_air = AirFx.new()
	_air.runner = _runner
	_air.life = life
	_air.reveal_enemies = true
	add_child(_air)
	_air._process(0.0)  # It takes the match, so the first records are not cleared with the last.
	advance(0.0)


func _exit_tree() -> void:
	if _runner != null:
		_runner.free()
		_runner = null


func _process(delta: float) -> void:
	advance(delta * 1000.0)


## Moves the demo clock on by `ms` and publishes the ticks it passes.
func advance(ms: float) -> void:
	_ms += ms
	var now: float = _ms * float(Sim.TICK_RATE) / 1000.0
	while _tick < floori(now):
		_tick += 1
		_publish()
	_runner.fraction = now - float(_tick)


## Whether the repairer is a building (a dock or a shed), not a medic squad.
func _has_building() -> bool:
	return look == &"weld" or look == &"drone"


func _records(tick: int) -> bool:
	if tick % PERIOD_TICKS != 0:
		return false
	return look != &"drone" or tick % DRONE_CYCLE_TICKS < DRONE_ACTIVE_TICKS


func _publish() -> void:
	_snap.tick = _tick
	var events: PackedInt32Array = PackedInt32Array()
	if _records(_tick):
		events = PackedInt32Array([World.Event.REPAIRED, REPAIRER_ID, 0, 0, UNIT_ID, 1, 30, 0])
	_snap.events = events
	_air.repairs().read(life)
	_air.repairs().emit(_snap, life, VIEW, 1, true)


func _draw() -> void:
	var tank: PackedVector2Array = PackedVector2Array(
		[Vector2(-22, 4), Vector2(0, -6), Vector2(22, 4), Vector2(0, 14)]
	)
	draw_colored_polygon(tank, BOX_COLOR)
	draw_colored_polygon(Transform2D(0.0, Vector2(0, -8)) * tank, BOX_TOP)
	if _has_building():
		var base: PackedVector2Array = PackedVector2Array(
			[Vector2(-24, 6), Vector2(0, -6), Vector2(24, 6), Vector2(0, 18)]
		)
		draw_colored_polygon(Transform2D(0.0, REPAIRER_PX) * base, BOX_COLOR)
		draw_colored_polygon(Transform2D(0.0, REPAIRER_PX + Vector2(0, -14)) * base, BOX_TOP)
