class_name RepairStage
extends Node2D
## One live demo of a repair effect for the Life page of the art gallery (plan P281): the real
## `AirFx` and `RepairFx`, fed the `REPAIRED` records a repairer of `look` writes once a second, on
## the real art (`RepairArt`): a repair building or a medic squad beside a tank. A demo clock steps
## whole ticks and gives `AirFx` the fraction through a runner that only says it. `look` is `weld`,
## `drone`, `glow_warm` (Patchers) or `glow_mint` (Menders). A drone gets records for three seconds,
## then none for five, so it flies out, hovers and returns. View only.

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
const DRONE_ACTIVE_TICKS: int = 45
const DRONE_CYCLE_TICKS: int = 120
## The faction of each look's art, the repairer's place against the unit (at the origin, world px)
## and the room left of the origin the stage needs at zoom 1.
const FACTION: Dictionary[StringName, StringName] = {
	&"weld": &"fossil", &"drone": &"renew", &"glow_warm": &"fossil", &"glow_mint": &"renew"
}
const REPAIRER_PX: Dictionary[StringName, Vector2] = {
	&"weld": Vector2(-96.0, -30.0),
	&"drone": Vector2(-150.0, -46.0),
	&"glow_warm": Vector2(-84.0, 4.0),
	&"glow_mint": Vector2(-84.0, 4.0),
}
const LEFT_PX: Dictionary[StringName, float] = {
	&"weld": 200.0, &"drone": 245.0, &"glow_warm": 130.0, &"glow_mint": 130.0
}

var look: StringName = &"weld"
var life: LifeSettings = DEFAULT_LIFE.duplicate() as LifeSettings

var _runner: RepairStageRunner = null
var _period: int = 1  ## The repairer's `repair_period_ticks`, from its def.
var _snap: MatchSnapshot = MatchSnapshot.new()
var _air: AirFx = null
var _ms: float = 0.0
var _tick: int = -1


func _ready() -> void:
	_runner = RepairStageRunner.new()
	var def: UnitDef = load("res://data/units/%s.tres" % TYPES[look]) as UnitDef
	_period = maxi(def.repair_period_ticks, 1)
	_runner.snapshot = _snap
	_snap.type_ids = [TYPES[look]] as Array[StringName]
	_snap.type_index = PackedInt32Array([0])
	_snap.unit_id = PackedInt32Array([REPAIRER_ID])
	var at: Vector2i = IsoProjection.px_to_ground(REPAIRER_PX[look])
	_dress()
	_snap.pos_x = PackedInt32Array([at.x])
	_snap.pos_y = PackedInt32Array([at.y])
	_air = AirFx.new()
	_air.runner = _runner
	_air.life = life
	_air.reveal_enemies = true
	add_child(_air)
	_air._process(0.0)  # It takes the match, so the first records are not cleared with the last.
	advance(0.0)


## The `AirFx` the stage drives.
func air() -> AirFx:
	return _air


func _exit_tree() -> void:
	if _runner != null:
		_runner.free()
		_runner = null


func _process(delta: float) -> void:
	if is_visible_in_tree():  # A hidden gallery page keeps its stages but does not run them.
		advance(delta * 1000.0)


## Moves the demo clock on by `ms` and publishes the ticks it passes.
func advance(ms: float) -> void:
	_ms += ms
	var now: float = _ms * float(Sim.TICK_RATE) / 1000.0
	while _tick < floori(now):
		_tick += 1
		_publish()
	_runner.fraction = now - float(_tick)


## The art: the repairer and the tank, y-sorted, under `AirFx`.
func _dress() -> void:
	var faction: StringName = FACTION[look]
	var ids: Array = RepairArt.IDS[faction]
	var rigs: Node2D = Node2D.new()
	rigs.name = "Art"
	rigs.y_sort_enabled = true
	add_child(rigs)
	var repairer: Node2D = RepairArt.rig(faction, ids[0] if look in [&"weld", &"drone"] else ids[1])
	repairer.position = REPAIRER_PX[look]
	rigs.add_child(repairer)
	rigs.add_child(RepairArt.rig(faction, ids[2]))


func _records(tick: int) -> bool:
	if tick % _period != 0:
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
