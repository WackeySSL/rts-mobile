extends GdUnitTestSuite
## The deploy aim in the main scene (plan P861, ADR 0063 section 8, `touch-ui-rules` "Building
## placement"): placement's deploy mode, begun by the DEPLOY button. The ghost of the Headquarters
## starts centred on the vehicle's tile (moved in at the map's edge); a second DEPLOY tap, the X,
## the vehicle leaving the selection, dying or setting up end it with nothing sent; the verdict is
## the player's known one with no reach (green far from every own building, GROUND on a building,
## OCCUPIED on another unit, never on the vehicle's own disc, OUTSIDE, CAP; an unseen enemy building
## does not count, a seen one does); the check mark sends exactly one DEPLOY (one id, the origin
## tile's centre) and ends the aim, and a red ghost's sends nothing; a hold sends nothing; DEPLOY is
## lit while the aim runs and a long-press on it does nothing (P861b); it and
## building placement and the order aims exclude each other; a turn of the phone keeps the aim and
## its tile, with the check mark and the X inside the safe area in both orientations. The vehicle
## is a fixture type (a light tank that deploys into the Headquarters; no shipped unit deploys
## before P859). Ids (player 1 the local one): its HQ 1, the vehicle 2, a second one 3, a rifle
## squad 4, the enemy's HQ 5, a light tank 6.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const PlacementRig: GDScript = preload("res://tests/input/support/placement_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const HQ: int = 1
const VEHICLE: int = 2
const SECOND: int = 3
const SQUAD: int = 4
const ENEMY_HQ: int = 5
const TANK: int = 6
const NOW: int = 100
const SPAWNS: Array[Array] = [
	[1, "headquarters", 6, 6],
	[1, "deployer", 14, 14],
	[1, "deployer", 19, 14],
	[1, "rifle_squad", 14, 18],
	[2, "renew_hq", 24, 24],
	[1, "light_tank", 12, 20],
]
const T: int = World.MILLI_PER_TILE
const C: int = World.TILE_CENTRE

var _window_size_before: Vector2i
var _main: Node2D
var _runner: MatchRunner
var _camera: RtsCamera
var _controller: PlayerController
var _placement: PlacementController
var _bar: CommandBar
var _sent: Array[Command] = []
var _buzzed: Array[int] = []


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	if is_instance_valid(_main):
		_main.free()
	UiScale.clear_override()
	CommandQueue.clear()
	get_window().size = _window_size_before


func test_deploy_starts_on_the_vehicle_and_a_second_tap_ends_it() -> void:
	await _open()
	assert_array([_type(HQ), _type(VEHICLE), _type(SQUAD)]).is_equal(
		[&"headquarters", &"deployer_probe", &"rifle_squad"]
	)
	await _select([VEHICLE])
	_press_deploy()
	assert_bool(_placement.active).is_true()
	assert_int(_placement.deploy.id).is_equal(VEHICLE)
	assert_int(_placement.type_index).is_equal(_snap().type_ids.find(&"headquarters"))
	assert_vector(_placement.foot).is_equal(Vector2i(3, 3))
	assert_vector(_placement.tile).is_equal(Vector2i(14, 14))  # Centred on the vehicle's tile.
	assert_vector(_placement.origin()).is_equal(Vector2i(13, 13))
	assert_int(_placement.reason).is_equal(Placement.Reason.OK)  # Its own disc does not count.
	_press_deploy()
	assert_bool(_placement.active).is_false()
	assert_int(_placement.deploy.id).is_equal(0)
	assert_array(_sent).is_empty()


## P861b (ADR 0063 section 8): DEPLOY is lit while its aim runs, as Board, Unload and Mine are,
## and goes dark when the aim ends by its X, a second tap or the vehicle leaving the selection.
func test_deploy_is_lit_while_its_aim_runs() -> void:
	await _open()
	await _select([VEHICLE])
	var button: Button = _bar.order_button(&"deploy")
	assert_bool(button.button_pressed).is_false()
	_press_deploy()
	assert_bool(_placement.active).is_true()
	assert_bool(button.button_pressed).is_true()
	assert_str(String(button.theme_type_variation)).is_equal(String(CommandBar.LIT_PLATE))
	_press_deploy()  # A second tap ends it.
	assert_bool(button.button_pressed).is_false()
	assert_str(String(button.theme_type_variation)).is_equal(String(CommandBar.PLATE))
	_press_deploy()
	_placement.cancel()  # The X.
	assert_bool(button.button_pressed).is_false()
	_press_deploy()
	await _select([SQUAD, VEHICLE])
	await _select([SQUAD])  # The vehicle left the selection: the aim ends, the button is dark.
	assert_bool(_placement.active).is_false()
	assert_bool(button.button_pressed).is_false()


## P861b (ADR 0063 section 8): a long-press on DEPLOY does nothing: a contact of `long_press_ms` or
## more neither starts the aim nor ends a running one, and leaves the button as the aim is; a
## shorter contact is a tap.
func test_a_long_press_on_deploy_does_nothing() -> void:
	await _open()
	await _select([VEHICLE])
	var now: Array[int] = [5000]
	_bar.clock = func() -> int: return now[0]
	var button: Button = _bar.order_button(&"deploy")
	var hold: int = _controller.settings.long_press_ms
	for running: bool in [false, true]:
		var why: String = "aim running" if running else "no aim"
		button.button_down.emit()
		now[0] += hold
		button.pressed.emit()
		assert_bool(_placement.active).override_failure_message(why).is_equal(running)
		assert_bool(button.button_pressed).override_failure_message(why).is_equal(running)
		button.button_down.emit()
		now[0] += hold - 1  # Short of a hold: a tap toggles.
		button.pressed.emit()
		assert_bool(_placement.active).override_failure_message(why).is_equal(not running)
		assert_bool(button.button_pressed).override_failure_message(why).is_equal(not running)
	# A contact let go off the button (no `pressed`) leaves no stale hold for a later press.
	button.button_down.emit()
	now[0] += hold
	button.button_up.emit()
	button.pressed.emit()
	assert_bool(_placement.active).is_true()
	assert_array(_sent).is_empty()


func test_no_aim_without_a_deployer_or_for_one_that_sets_up() -> void:
	await _open()
	for ids: Array in [[], [SQUAD], [TANK, SQUAD], [HQ], [ENEMY_HQ]]:
		await _select(ids)
		_press_deploy()
		assert_bool(_placement.active).override_failure_message(str(ids)).is_false()
	await _select([VEHICLE])
	_set_up(VEHICLE)
	_press_deploy()
	assert_bool(_placement.active).is_false()
	assert_bool(_placement.begin_deploy(VEHICLE)).is_false()
	assert_bool(_placement.begin_deploy(SQUAD)).is_false()
	assert_bool(_placement.begin_deploy(SECOND)).is_false()  # Not in the selection.
	assert_array(_sent).is_empty()


func test_the_aim_takes_the_lowest_own_id_and_starts_inside_the_map() -> void:
	await _open()
	await _select([SECOND, VEHICLE, SQUAD])
	_press_deploy()
	assert_int(_placement.deploy.id).is_equal(VEHICLE)
	_placement.cancel()
	var snap: MatchSnapshot = _snap()
	var row: int = snap.index_of(VEHICLE)
	var last: Vector2i = Vector2i(snap.map_cols - 1, snap.map_rows - 1)
	for case: Array in [
		[Vector2i(0, 0), Vector2i(1, 1)],
		[Vector2i(0, 9), Vector2i(1, 9)],
		[last, last - Vector2i.ONE],
		[Vector2i(9, last.y), Vector2i(9, last.y - 1)],
	]:
		snap.pos_x[row] = case[0].x * T + C
		snap.pos_y[row] = case[0].y * T + C
		var tile: Vector2i = DeployAim.start_tile(snap, row, Vector2i(3, 3))
		assert_vector(tile).override_failure_message(str(case[0])).is_equal(case[1])


func test_the_verdict_is_the_known_one_with_no_reach() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	var snap: MatchSnapshot = _snap()
	for case: Array in [
		[Vector2i(22, 8), Placement.Reason.OK],  # Far from the HQ: no reach for a deploy.
		[Vector2i(7, 7), Placement.Reason.GROUND],  # On the own Headquarters.
		[Vector2i(14, 18), Placement.Reason.OCCUPIED],  # On the rifle squad.
		[Vector2i(19, 14), Placement.Reason.OCCUPIED],  # On the second vehicle.
		[Vector2i(14, 14), Placement.Reason.OK],  # On the vehicle itself.
		[Vector2i(0, 12), Placement.Reason.OUTSIDE],
	]:
		_ghost_to(case[0])
		var why: String = str(case[0])
		assert_int(_placement.reason).override_failure_message(why).is_equal(case[1])
		assert_bool(_placement.fits()).override_failure_message(why).is_equal(case[1] == 0)
	_ghost_to(Vector2i(22, 8))
	snap.building_cap = 1
	_rejudge()
	assert_int(_placement.reason).is_equal(Placement.Reason.CAP)
	assert_array(_sent).is_empty()


## A light tank (radius 400, speed 120) on the tile next to the footprint's edge: OCCUPIED with
## the command lag (where it may be when the DEPLOY lands), free without it.
func test_the_verdict_counts_the_command_lag() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	assert_array([_type(TANK)]).is_equal([&"light_tank"])
	_ghost_to(Vector2i(12, 22))  # Rows 21-23 below the tank's tile (12, 20).
	assert_int(_placement.reason).is_equal(Placement.Reason.OCCUPIED)
	var snap: MatchSnapshot = _snap()
	var hq: int = snap.type_ids.find(&"headquarters")
	var row: int = snap.index_of(VEHICLE)
	var known: PlacementInput = DeployAim.known_input(snap, 1)
	assert_int(Placement.known_reason(known, 1, hq, 11, 21, 0, row)).is_equal(Placement.Reason.OK)


## While the vehicle still rolls out of its factory the sim drops a DEPLOY: the check mark waits.
func test_the_check_mark_waits_while_the_vehicle_rolls_out() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	_ghost_to(Vector2i(22, 8))
	var snap: MatchSnapshot = _snap()
	snap.exit_left[snap.index_of(VEHICLE)] = 12
	_placement.refresh()
	assert_bool(_placement.active).is_true()
	assert_bool(_placement.rolling_out).is_true()
	assert_bool(_placement.fits()).is_true()  # Green, but not yet confirmable.
	assert_bool(_placement.can_confirm()).is_false()
	assert_bool(_placement.confirm()).is_false()
	snap.exit_left[snap.index_of(VEHICLE)] = 0
	_placement.refresh()
	assert_bool(_placement.can_confirm()).is_true()
	assert_array(_sent).is_empty()
	_placement.cancel()
	snap.exit_left[snap.index_of(VEHICLE)] = 12
	_press_deploy()  # Begun while rolling out: dimmed from the start.
	assert_bool(_placement.rolling_out).is_true()
	assert_bool(_placement.can_confirm()).is_false()


## A PLACE in flight holds the ghost: neither the DEPLOY button nor `begin_deploy` takes it over.
func test_no_deploy_aim_while_a_place_is_pending() -> void:
	await _open()
	await _select([VEHICLE])
	var snap: MatchSnapshot = _snap()
	var plant: int = snap.type_ids.find(&"power_plant")
	PlacementRig.make_ready(snap, plant)
	assert_bool(_placement.begin(plant)).is_true()
	_ghost_to(Vector2i(11, 7))
	assert_bool(_placement.confirm()).is_true()
	assert_bool(_placement.pending).is_true()
	assert_bool(_placement.begin_deploy(VEHICLE)).is_false()
	_press_deploy()
	assert_int(_placement.deploy.id).is_equal(0)
	assert_int(_placement.type_index).is_equal(plant)
	assert_bool(_placement.pending).is_true()
	assert_array(_sent).has_size(1)
	assert_int(_sent[0].type).is_equal(Command.Type.PLACE)


func test_an_unseen_enemy_building_does_not_count_and_a_seen_one_does() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	var snap: MatchSnapshot = _snap()
	var enemy: int = snap.index_of(ENEMY_HQ)
	var cell: int = snap.pos_y[enemy] / T * snap.map_cols + snap.pos_x[enemy] / T
	snap.fog.visible[cell] = 0
	_rejudge()
	_ghost_to(Vector2i(25, 25))
	assert_int(_placement.reason).is_equal(Placement.Reason.OK)  # Unknown: the arrival refuses it.
	snap.fog.visible[cell] = 1
	_placement.refresh()  # A tick does not judge it again: once per tile change.
	assert_int(_placement.reason).is_equal(Placement.Reason.OK)
	_rejudge()  # Seen now.
	assert_int(_placement.reason).is_equal(Placement.Reason.GROUND)
	snap.fog.visible[cell] = 0
	var cap: int = snap.ghost_id.size() / snap.ghost_count.size()
	assert_int(cap).is_greater(0)
	snap.ghost_id[cap] = ENEMY_HQ  # Player 1's first last-seen record: the enemy HQ.
	snap.ghost_type[cap] = snap.type_index[enemy]
	snap.ghost_owner[cap] = 2
	snap.ghost_cell[cap] = cell
	snap.ghost_count[1] = 1
	_rejudge()  # Out of sight, remembered.
	assert_int(_placement.reason).is_equal(Placement.Reason.GROUND)


func test_the_check_mark_sends_one_deploy_and_ends_the_aim() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	_ghost_to(Vector2i(7, 7))
	assert_bool(_placement.can_confirm()).is_false()  # Red: the check mark is dimmed.
	assert_bool(_placement.confirm()).is_false()
	assert_array(_sent).is_empty()
	_ghost_to(Vector2i(22, 8))
	assert_bool(_placement.confirm()).is_true()
	assert_array(_sent).has_size(1)
	var deploy: Command = _sent[0]
	assert_array([deploy.type, deploy.player_id]).is_equal([Command.Type.DEPLOY, 1])
	assert_array(deploy.unit_ids).is_equal(PackedInt32Array([VEHICLE]))
	assert_array([deploy.target_x, deploy.target_y]).is_equal([21 * T + C, 7 * T + C])
	assert_int(deploy.target_id).is_equal(0)
	assert_array(deploy.payload).is_empty()
	assert_bool(_placement.active).is_false()  # No pending: what follows is the vehicle's.
	assert_bool(_placement.pending).is_false()
	assert_int(_placement.deploy.id).is_equal(0)
	assert_array(_buzzed).is_equal([_controller.settings.haptic_ms])
	assert_bool(_placement.confirm()).is_false()
	assert_array(_sent).has_size(1)


func test_the_x_the_selection_death_and_the_set_up_end_it_with_nothing_sent() -> void:
	await _open()
	for ending: String in ["x", "deselect", "other", "dies", "sets_up", "match"]:
		await _select([VEHICLE])
		_press_deploy()
		assert_bool(_placement.active).override_failure_message(ending).is_true()
		var snap: MatchSnapshot = _snap()
		var row: int = snap.index_of(VEHICLE)
		match ending:
			"x":
				_placement.cancel()
			"deselect":
				_controller.selection.clear()
			"other":
				_controller.selection.set_ids(PackedInt32Array([SECOND]))
			"dies":
				snap.hp[row] = 0
				_placement.refresh()
			"sets_up":
				_set_up(VEHICLE)
				_placement.refresh()
			"match":
				snap.match_serial += 1
				_placement.refresh()
		assert_bool(_placement.active).override_failure_message(ending).is_false()
		assert_int(_placement.deploy.id).override_failure_message(ending).is_equal(0)
		if ending in ["dies", "sets_up", "match"]:
			await _open()
	assert_array(_sent).is_empty()


func test_a_hold_and_a_tap_on_the_ghost_send_nothing_and_a_ground_tap_moves_it() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	for kind: GestureEvent.Kind in [GestureEvent.Kind.LONG_PRESS, GestureEvent.Kind.TAP]:
		var gesture: GestureEvent = GestureEvent.new(kind)
		gesture.position = _screen_of(Vector2i(14, 14))
		_controller.handle_gesture(gesture)
		assert_vector(_placement.tile).is_equal(Vector2i(14, 14))
	var tap: GestureEvent = GestureEvent.new(GestureEvent.Kind.TAP)
	tap.position = _screen_of(Vector2i(14, 9))
	_controller.handle_gesture(tap)  # A ground tap off the ghost moves it there.
	assert_vector(_placement.tile).is_equal(Vector2i(14, 9))
	assert_bool(_placement.active).is_true()
	assert_array(_sent).is_empty()
	assert_int(_runner.snapshot.index_of(VEHICLE)).is_greater_equal(0)


func test_deploy_placement_and_the_order_aims_exclude_each_other() -> void:
	await _open()
	await _select([VEHICLE])
	var carry: CarryAim = _main.get_node("CarryAim")
	carry.mode = CarryAim.Mode.MINE
	_press_deploy()
	assert_int(carry.mode).is_equal(CarryAim.Mode.NONE)  # The deploy aim owns the taps.
	assert_bool(_placement.begin(_snap().type_ids.find(&"power_plant"))).is_true()
	assert_int(_placement.deploy.id).is_equal(0)  # A building card replaced the deploy.
	_placement.cancel()
	_press_deploy()
	assert_int(_placement.deploy.id).is_equal(VEHICLE)
	var strike: StrikeAim = _main.get_node("StrikeAim")
	strike.active = true
	strike.changed.emit()
	assert_bool(_placement.active).is_false()
	assert_int(_placement.deploy.id).is_equal(0)
	assert_array(_sent).is_empty()


func test_a_turn_keeps_the_aim_and_its_tile_and_the_controls_stay_inside_the_safe_area() -> void:
	await _open()
	await _select([VEHICLE])
	_press_deploy()
	_ghost_to(Vector2i(18, 10))
	await await_idle_frame()
	_assert_controls(&"android_6in")
	var portrait: UiMetrics = UiProfiles.by_name(&"android_6in_portrait")
	UiScale.set_override(portrait)
	get_window().size = portrait.window_size
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(_placement.active).is_true()
	assert_int(_placement.deploy.id).is_equal(VEHICLE)
	assert_vector(_placement.tile).is_equal(Vector2i(18, 10))
	_camera.centre_on(IsoProjection.cell_centre_px(18, 10))
	await await_idle_frame()
	_assert_controls(&"android_6in_portrait")
	assert_array(_sent).is_empty()


## The check mark and the X show, each at least 64 dp, inside the safe area.
func _assert_controls(why: String) -> void:
	var safe: Rect2 = UiScale.safe_rect_base()
	for name: String in ["PlaceConfirm", "PlaceCancel"]:
		var button: Control = _main.get_node("Hud").find_child(name, true, false)
		var at: Rect2 = button.get_global_rect()
		var tag: String = "%s %s %s in %s" % [why, name, at, safe]
		assert_bool(button.is_visible_in_tree()).override_failure_message(tag).is_true()
		assert_bool(safe.grow(1.0).encloses(at)).override_failure_message(tag).is_true()
		assert_float(minf(at.size.x, at.size.y)).override_failure_message(tag).is_greater_equal(
			UiScale.dp(GhostControls.ACTION_DP) - 1.0
		)


func _type(id: int) -> StringName:
	var snap: MatchSnapshot = _snap()
	return snap.type_ids[snap.type_index[snap.index_of(id)]]


func _press_deploy() -> void:
	_bar.order_button(&"deploy").pressed.emit()


## Puts the vehicle `id` in set-up in the published snapshot: a spot and a `ready_tick` ahead.
func _set_up(id: int) -> void:
	var snap: MatchSnapshot = _snap()
	var row: int = snap.index_of(id)
	snap.tick = NOW
	snap.deploy_cell[row] = 1
	snap.ready_tick[row] = NOW + 20


## The ghost on tile `tile` by a ghost drag whose finger is `ghost_lift_dp` below it.
func _ghost_to(tile: Vector2i) -> void:
	_camera.centre_on(IsoProjection.cell_centre_px(tile.x, tile.y))
	var drag: GestureEvent = GestureEvent.new(GestureEvent.Kind.GHOST_DRAG)
	drag.position = _screen_of(tile) + Vector2(0.0, UiScale.dp(_controller.settings.ghost_lift_dp))
	_controller.handle_gesture(drag)
	assert_vector(_placement.tile).is_equal(tile)


## Judges the ghost again on a fresh known input, as the next snapshot would, by moving it one tile
## away and back (it is judged once per tile change, never per tick).
func _rejudge() -> void:
	var tile: Vector2i = _placement.tile
	_placement.deploy.clear()
	_placement.deploy.id = VEHICLE
	_ghost_to(tile + Vector2i(0, 1) if tile.y < 20 else tile - Vector2i(0, 1))
	_placement.deploy.clear()
	_placement.deploy.id = VEHICLE
	_ghost_to(tile)


func _screen_of(tile: Vector2i) -> Vector2:
	return _camera.world_to_screen(IsoProjection.cell_centre_px(tile.x, tile.y))


func _snap() -> MatchSnapshot:
	return _runner.snapshot


func _select(ids: Array) -> void:
	_controller.selection.set_ids(PackedInt32Array(ids))
	await await_idle_frame()


func _deployer() -> UnitDef:
	var def: UnitDef = (load("res://data/units/light_tank.tres") as UnitDef).duplicate()
	def.type_id = &"deployer_probe"
	def.deploys_to = load("res://data/units/headquarters.tres")
	def.deploy_ticks = 45
	return def


## A new main scene on the 6-inch phone in landscape, the Commands and the buzzes caught.
func _open() -> void:
	if is_instance_valid(_main):
		_main.free()
	var phone: UiMetrics = UiProfiles.by_name(&"android_6in")
	UiScale.set_override(phone)
	get_window().size = phone.window_size
	await await_idle_frame()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_runner = _main.get_node("MatchRunner")
	var spawns: Array[SpawnDef] = []
	var fixture: UnitDef = _deployer()
	for entry: Array in SPAWNS:
		var made: SpawnDef = Rig.spawn(entry[0], "light_tank", entry[2], entry[3])
		made.unit = (
			fixture if entry[1] == "deployer" else load("res://data/units/%s.tres" % entry[1])
		)
		spawns.append(made)
	var scenario: ScenarioDef = Rig.scenario(spawns)
	scenario.local_player = 1
	scenario.roster.append(load("res://data/units/power_plant.tres") as UnitDef)
	_runner.scenario = scenario
	_runner.paused = true
	add_child(_main)
	await await_idle_frame()
	_camera = _main.get_node("Camera")
	_controller = _main.get_node("PlayerController")
	_placement = _main.get_node("PlacementController")
	_bar = _main.get_node("Hud").find_child("CommandBar", true, false)
	_sent.clear()
	_buzzed.clear()
	_controller.vibrate = func(ms: int) -> void: _buzzed.append(ms)
	_controller.command_sink = func(command: Command) -> void: _sent.append(command)
	var fog: FogGrid = _snap().fog
	for cell: int in fog.cells:
		fog.explored[cell] = 1
		fog.visible[cell] = 1
