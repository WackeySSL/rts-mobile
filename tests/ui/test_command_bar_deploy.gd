extends GdUnitTestSuite
## The DEPLOY order in the main scene at the six sizes of ScreenSizes.ALL (plan P860, ADR 0063
## section 8, `touch-ui-rules`): it shows for a selection that holds an own HQ vehicle that is not
## setting up (the lowest id of several), hides for none, an enemy one or a setting-up one, is at
## least 56 x 48 dp, wraps into the bar's second row like the other orders, and a tap on it emits
## `order_pressed(&"deploy")` and sends no Command (P861 builds the aim). A setting-up vehicle's
## chip shows the progress ring. The vehicle is a fixture type (a light tank that deploys into the
## Headquarters; no shipped unit deploys before P859). Rows (player 1 the local one): the vehicle 1,
## a second one 2, an enemy one 3, a light tank 4, a rifle squad 5, a Shot Truck 6, a Bunk Wagon 7.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const PlacementRig: GDScript = preload("res://tests/input/support/placement_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const VEHICLE: int = 1
const SECOND: int = 2
const ENEMY: int = 3
const TANK: int = 4
const SQUAD: int = 5
const TRUCK: int = 6
const WAGON: int = 7
const SET_UP_TICKS: int = 45
const NOW: int = 100
const SPAWNS: Array[Array] = [
	[1, "deployer", 14, 14],
	[1, "deployer", 16, 14],
	[2, "deployer", 24, 24],
	[1, "light_tank", 12, 20],
	[1, "rifle_squad", 14, 18],
	[1, "fossil_shot_truck", 10, 10],
	[1, "fossil_bunk_wagon", 10, 20],
]

var _window_size_before: Vector2i
var _main: Node2D
var _controller: PlayerController
var _bar: CommandBar
var _sent: Array[Command] = []
var _pressed: Array[StringName] = []


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	HudLayout.bottom_zone_dp = 0.0
	CommandQueue.clear()


func test_deploy_shows_for_an_own_deployer_that_is_not_setting_up_at_every_size() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var why: String = str(size)
		for ids: Array in [
			[VEHICLE], [SECOND], [VEHICLE, SECOND], [VEHICLE, TANK], [SQUAD, SECOND]
		]:
			await _select(ids)
			(
				assert_bool(_deploy().is_visible_in_tree())
				. override_failure_message(why + str(ids))
				. is_true()
			)
		for ids: Array in [[], [TANK], [SQUAD, TRUCK], [ENEMY], [ENEMY, TANK]]:
			await _select(ids)
			assert_bool(_deploy().visible).override_failure_message(why + str(ids)).is_false()


func test_deploy_acts_on_the_lowest_id_deployer_only() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	_set_up(VEHICLE, NOW + 20)  # The lowest id is setting up, the second one is not: the order hides.
	await _select([SECOND, VEHICLE])
	assert_bool(_deploy().visible).is_false()
	assert_int(DeployOrder.target(_snap(), PackedInt32Array([SECOND, VEHICLE]), 1)).is_equal(
		_snap().index_of(VEHICLE)
	)
	await _select([SECOND])
	assert_bool(_deploy().visible).is_true()


func test_deploy_hides_in_the_set_up_and_the_chip_shows_the_ring_at_every_size() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var why: String = str(size)
		await _select([VEHICLE])
		var ring: DeployRing = _chip_ring()
		assert_bool(_deploy().visible).override_failure_message(why).is_true()
		assert_bool(ring.visible).override_failure_message(why).is_false()
		_set_up(VEHICLE, NOW + 27)  # 18 of 45 ticks gone: 40 percent.
		await _select([])
		await _select([VEHICLE])
		assert_bool(_deploy().visible).override_failure_message(why).is_false()
		assert_bool(ring.is_visible_in_tree()).override_failure_message(why).is_true()
		assert_int(ring.percent).override_failure_message(why).is_equal(40)
		assert_float(ring.size.x).override_failure_message(why).is_greater(UiScale.dp(24.0))
		_snap().tick = NOW + 9  # Nine ticks on: 27 of 45 gone.
		_controller.selection.set_ids(PackedInt32Array([VEHICLE]))
		_bar._fill(PackedInt32Array([VEHICLE]))
		assert_int(ring.percent).override_failure_message(why).is_equal(60)
		_snap().ready_tick[_snap().index_of(VEHICLE)] = 0  # The swap: not setting up any more.
		_snap().carry_mode[_snap().index_of(VEHICLE)] = 0
		_bar._fill(PackedInt32Array([VEHICLE]))
		assert_bool(ring.visible).override_failure_message(why).is_false()
		assert_bool(_deploy().visible).override_failure_message(why).is_true()


func test_the_ring_follows_the_set_up_rule() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var snap: MatchSnapshot = _snap()
	var own: int = snap.index_of(VEHICLE)
	var other: int = snap.index_of(ENEMY)
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(-1)  # Not setting up.
	_set_up(VEHICLE, NOW + SET_UP_TICKS)
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(0)
	snap.ready_tick[own] = NOW  # At its end: full.
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(100)
	snap.ready_tick[own] = NOW - 5  # Past it: held at 100.
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(100)
	snap.carry_mode[own] = 0  # A cancelled set-up keeps a stale ready_tick: no ring.
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(-1)
	snap.carry_mode[own] = Deploy.DEPLOYING
	snap.ready_tick[own] = 0  # Still driving to its spot: no ring.
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(-1)
	snap.carry_mode[other] = Deploy.DEPLOYING
	snap.ready_tick[other] = NOW + 5
	assert_int(DeployOrder.progress(snap, other, 1)).is_equal(-1)  # Only the player's own.


func test_no_ring_without_set_up_ticks_and_no_order_for_a_dead_deployer() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var snap: MatchSnapshot = _snap()
	var own: int = snap.index_of(VEHICLE)
	_set_up(VEHICLE, NOW + 10)
	snap.type_deploy_ticks[snap.type_index[own]] = 0  # No division by zero: no ring.
	assert_int(DeployOrder.progress(snap, own, 1)).is_equal(-1)
	snap.carry_mode[own] = 0
	snap.hp[own] = 0  # A dead deployer is no target.
	assert_int(DeployOrder.target(snap, PackedInt32Array([VEHICLE]), 1)).is_equal(-1)
	assert_bool(DeployOrder.shows(snap, PackedInt32Array([VEHICLE]), 1)).is_false()


func test_a_reused_chip_drops_the_ring() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	_set_up(VEHICLE, NOW + 27)
	await _select([VEHICLE])
	var ring: DeployRing = _chip_ring()
	assert_bool(ring.visible).is_true()
	await _select([TANK])  # The first chip now shows the tank: no ring on it.
	assert_bool(_chip_ring().visible).is_false()
	assert_bool(ring.visible).is_false()


func test_deploy_is_at_least_56_by_48_dp_and_inside_the_bar_at_every_size() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var why: String = str(size)
		await _select([VEHICLE])
		var button: Button = _deploy()
		assert_float(button.size.x).override_failure_message(why).is_greater_equal(
			UiScale.dp(56.0) - 0.5
		)
		assert_float(button.size.y).override_failure_message(why).is_greater_equal(
			UiScale.dp(48.0) - 0.5
		)
		assert_str((button.get_node("Face/Word") as Label).text).is_equal("DEPLOY")
		assert_object((button.get_node("Face/Glyph") as TextureRect).texture).is_not_null()
		_assert_inside(button, why)


func test_deploy_wraps_into_the_second_row_like_the_other_orders() -> void:
	var wrapped: int = 0
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var why: String = str(size)
		await _select([VEHICLE])
		var snap: MatchSnapshot = _snap()
		PlacementRig.make_ready(snap)  # The Ready chip beside BUILD narrows the bar's room.
		snap.tick += 1
		(_main.get_node("Hud").find_child("BuildButton", true, false) as BuildButton).refresh(snap)
		for order: Dictionary in CommandBar.ORDERS:  # Every order at once: a crowded bar.
			if order["id"] != &"stop":
				_bar.order_button(order["id"]).visible = true
		await await_idle_frame()
		await await_idle_frame()
		var orders: OrderFlow = _bar.find_child("Orders", true, false) as OrderFlow
		var first: Button = _bar.order_button(&"home")
		_assert_inside(_deploy(), why)
		assert_int(orders.rows()).override_failure_message(why).is_less_equal(CommandBar.ORDER_ROWS)
		if orders.rows() > 1:  # Wrapped: the last order is under the first row, none is cut.
			wrapped += 1
			var last: Button = _bar.order_button(&"sell")
			(
				assert_float(last.get_global_rect().position.y)
				. override_failure_message(why)
				. is_greater_equal(first.get_global_rect().end.y - 1.0)
			)
			for order: Dictionary in CommandBar.ORDERS:
				_assert_inside(_bar.order_button(order["id"]), why + str(order["id"]))
	assert_int(wrapped).override_failure_message("no size wrapped the orders").is_greater(0)


func test_a_tap_emits_the_order_and_sends_no_command() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		await _select([VEHICLE])
		_tap(_deploy())
		await await_idle_frame()
		assert_array(_pressed).override_failure_message(str(size)).is_equal([&"deploy"])
		assert_array(_sent).override_failure_message(str(size)).is_empty()
		assert_int(CommandQueue.pending()).override_failure_message(str(size)).is_equal(0)
		assert_bool(_deploy().visible).override_failure_message(str(size)).is_true()


## A light tank that deploys into the Headquarters, in 45 ticks.
func _deployer() -> UnitDef:
	var def: UnitDef = (load("res://data/units/light_tank.tres") as UnitDef).duplicate()
	def.type_id = &"deployer_probe"
	def.deploys_to = load("res://data/units/headquarters.tres")
	def.deploy_ticks = SET_UP_TICKS
	return def


## Puts the vehicle `id` in set-up in the published snapshot (the snapshot's tick is NOW): the
## DEPLOYING mode, a spot and `ready_at` as its `ready_tick`.
func _set_up(id: int, ready_at: int) -> void:
	var snap: MatchSnapshot = _snap()
	var row: int = snap.index_of(id)
	snap.tick = NOW
	snap.carry_mode[row] = Deploy.DEPLOYING
	snap.deploy_cell[row] = 1
	snap.ready_tick[row] = ready_at


func _assert_inside(button: Button, why: String) -> void:
	var bar: Rect2 = _bar.get_global_rect().grow(1.0)
	assert_bool(button.is_visible_in_tree()).override_failure_message(why).is_true()
	(
		assert_bool(bar.encloses(button.get_global_rect()))
		. override_failure_message("%s: %s in %s" % [why, button.get_global_rect(), bar])
		. is_true()
	)


func _snap() -> MatchSnapshot:
	return (_main.get_node("MatchRunner") as MatchRunner).snapshot


func _deploy() -> Button:
	return _bar.order_button(&"deploy")


func _chip_ring() -> DeployRing:
	return _bar.find_child("Chip", true, false).find_child("DeployRing", true, false) as DeployRing


func _select(ids: Array) -> void:
	_controller.selection.set_ids(PackedInt32Array(ids))
	await await_idle_frame()
	await await_idle_frame()


func _tap(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	TouchEvents.press(get_viewport(), 0, at)
	TouchEvents.release(get_viewport(), 0, at)


func _open(size: Vector2i) -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	UiScale.clear_override()
	get_window().size = size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	var spawns: Array[SpawnDef] = []
	var fixture: UnitDef = _deployer()
	for entry: Array in SPAWNS:
		var made: SpawnDef = Rig.spawn(entry[0], "light_tank", entry[2], entry[3])
		if entry[1] == "deployer":
			made.unit = fixture
		else:
			made.unit = load("res://data/units/%s.tres" % entry[1])
		spawns.append(made)
	(_main.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario(spawns)
	_main.get_node("MatchRunner").paused = true
	add_child(_main)
	await await_idle_frame()
	_controller = _main.get_node("PlayerController")
	_bar = _main.get_node("Hud").find_child("CommandBar", true, false)
	_sent.clear()
	_pressed.clear()
	_controller.command_sink = func(command: Command) -> void: _sent.append(command)
	_bar.order_pressed.connect(func(id: StringName) -> void: _pressed.append(id))
	await await_idle_frame()
