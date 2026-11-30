extends GdUnitTestSuite
## CTRL1: a double-tap on the ground with own units selected is an attack-move. Through the real
## TouchInput, GestureRecognizer and PlayerController of the main scene at the six screens
## (ScreenSizes.ALL), with a fake clock. The first tap is a MOVE at once (a single tap never waits);
## a second tap inside `double_tap_ms` and `double_tap_slop_dp`, on the ground again with the same
## units still selected, sends one ATTACK_MOVE for them to its own point, so the Commands are
## exactly MOVE then ATTACK_MOVE. Every other second tap keeps its own rule. Also pins that the
## long-press time comes from data and a shorter hold is no long press.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/input/support/orders_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const SETTINGS_PATH: String = "res://data/input_settings.tres"
const FIELD_CELL: Vector2 = Vector2(0.0, 528.0)  ## The middle of the field's tile (16, 16).
const TANKERS: Array[int] = [Rig.TANKER_A, Rig.TANKER_B]
const ARMY: Array[int] = [Rig.TANK, Rig.RIFLE]

var _window_size_before: Vector2i
var _rig: Rig = Rig.new()


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	_rig = Rig.new()
	var scene: Node2D = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	(scene.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()
	add_child(scene)
	await await_idle_frame()
	_rig.bind(scene)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_double_tap_on_the_ground_sends_move_then_attack_move_to_the_second_point() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		var note: String = str(size)
		_select(ARMY)
		var first: Vector2 = _ground_screen()
		var second: Vector2 = first + Vector2(UiScale.dp(10.0), 0.0)
		_rig.tap_then(first, second)
		assert_array(_types()).override_failure_message(note).is_equal(
			[Command.Type.MOVE, Command.Type.ATTACK_MOVE]
		)
		for command: Command in _rig.sent:
			assert_int(command.player_id).is_equal(1)
			assert_array(command.unit_ids).override_failure_message(note).is_equal(ARMY)
		_assert_point(_rig.sent[0], first, note)
		_assert_point(_rig.sent[1], second, note)  # The second tap's point, not the first's.
		assert_array(_rig.controller.selection.selected).is_equal(ARMY)  # Never a deselect.


func test_a_single_tap_on_the_ground_is_one_move_and_waits_for_nothing() -> void:
	await _show(ScreenSizes.LANDSCAPE[1])
	_select(ARMY)
	var at: Vector2 = _ground_screen()
	_rig.tap(at)
	assert_array(_types()).is_equal([Command.Type.MOVE])  # Sent on the release, before any wait.
	_rig.now_ms += 5000
	_rig.touch._process(0.0)
	assert_array(_types()).is_equal([Command.Type.MOVE])


func test_the_attack_move_replaces_the_move_in_the_sim() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_rig.send_to_the_sim()
	_select(ARMY)
	var first: Vector2 = _ground_screen()
	_rig.tap_then(first, first + Vector2(UiScale.dp(8.0), 0.0))
	_rig.runner.run_ticks(2)
	var world: World = _rig.runner.world
	for id: int in ARMY:
		var row: int = world.index_of(id)
		assert_int(world.order[row]).is_equal(World.Order.ATTACK_MOVE)
	assert_int(world.dropped_commands).is_equal(0)


func test_a_double_tap_on_an_own_unit_selects_its_type_and_sends_nothing() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_rig.tap_unit(Rig.RIFLE, true)
	assert_array(_rig.sent).is_empty()
	assert_array(_rig.controller.selection.selected).contains([Rig.RIFLE])


func test_a_double_tap_on_the_ground_with_nothing_selected_sends_nothing() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _show(size)
		_rig.tap_then(_ground_screen(), _ground_screen() + Vector2(4.0, 0.0))
		assert_array(_rig.sent).override_failure_message(str(size)).is_empty()
		assert_array(_rig.controller.selection.selected).is_empty()


func test_a_ground_tap_then_an_enemy_attacks_and_never_attack_moves() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_select(ARMY)
	var row: int = _rig.runner.snapshot.index_of(Rig.ENEMY_RIFLE)
	var enemy_at: Vector2 = IsoProjection.ground_to_px(
		_rig.runner.snapshot.pos_x[row], _rig.runner.snapshot.pos_y[row]
	)
	_rig.aim(enemy_at)
	var enemy: Vector2 = _rig.units.unit_screen_position(row)
	_rig.tap_then(enemy + Vector2(0.0, UiScale.dp(30.0)), enemy)
	assert_array(_types()).is_equal([Command.Type.MOVE, Command.Type.ATTACK])


func test_a_ground_tap_then_an_own_unit_selects_and_never_attack_moves() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_select([Rig.TANK])
	var row: int = _rig.runner.snapshot.index_of(Rig.RIFLE)
	_rig.aim(
		IsoProjection.ground_to_px(_rig.runner.snapshot.pos_x[row], _rig.runner.snapshot.pos_y[row])
	)
	var rifle: Vector2 = _rig.units.unit_screen_position(row)
	_rig.tap_then(rifle + Vector2(0.0, UiScale.dp(30.0)), rifle)
	assert_array(_types()).is_equal([Command.Type.MOVE])
	assert_array(_rig.controller.selection.selected).contains([Rig.RIFLE])


func test_taps_too_far_apart_or_too_slow_are_two_moves() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	var settings: InputSettings = load(SETTINGS_PATH) as InputSettings
	var first: Vector2 = _ground_screen()
	_select(ARMY)
	_rig.tap_then(first, first + Vector2(UiScale.dp(settings.double_tap_slop_dp + 8.0), 0.0))
	assert_array(_types()).is_equal([Command.Type.MOVE, Command.Type.MOVE])
	_rig.sent.clear()
	_rig.tap_then(first, first + Vector2(UiScale.dp(4.0), 0.0), settings.double_tap_ms + 60)
	assert_array(_types()).is_equal([Command.Type.MOVE, Command.Type.MOVE])


func test_a_selection_of_a_headquarters_orders_nothing_and_a_barracks_only_rallies() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_select([Rig.HQ])
	_rig.tap_then(_ground_screen(), _ground_screen() + Vector2(4.0, 0.0))
	assert_array(_rig.sent).is_empty()
	_select([Rig.BARRACKS])
	_rig.tap_then(_ground_screen(), _ground_screen() + Vector2(4.0, 0.0))
	assert_array(_types()).is_equal([Command.Type.RALLY, Command.Type.RALLY])


func test_tankers_on_plain_ground_follow_a_move_and_on_a_field_they_load() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_select(TANKERS)
	var ground: Vector2 = _ground_screen()
	_rig.tap_then(ground, ground + Vector2(4.0, 0.0))
	assert_array(_types()).is_equal([Command.Type.MOVE, Command.Type.ATTACK_MOVE])
	_rig.sent.clear()
	_rig.aim(FIELD_CELL)
	var field: Vector2 = _rig.camera.world_to_screen(FIELD_CELL)
	_rig.tap_then(field, field + Vector2(4.0, 0.0))
	assert_array(_types()).is_equal([Command.Type.HARVEST, Command.Type.HARVEST])


func test_the_strike_aim_wins_over_the_attack_move() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_select(ARMY)
	_rig.controller.strike_aim.active = true
	_rig.tap_then(_ground_screen(), _ground_screen() + Vector2(4.0, 0.0))
	assert_array(_rig.sent).is_empty()


func test_the_long_press_time_comes_from_data_and_a_shorter_hold_is_a_tap() -> void:
	var settings: InputSettings = load(SETTINGS_PATH) as InputSettings
	assert_int(settings.long_press_ms).is_equal(400)
	var rec: GestureRecognizer = GestureRecognizer.new()
	rec.configure(settings, 1.0)
	var out: Array[GestureEvent] = []
	var at: Vector2 = Vector2(100, 200)
	rec.touch_down(0, at, 0)
	rec.advance(settings.long_press_ms - 50)  # 350 ms: no long press yet.
	assert_int(rec.take_events(out)).is_equal(0)
	rec.touch_up(0, at, settings.long_press_ms - 50)
	assert_int(rec.take_events(out)).is_equal(1)
	assert_int(out[0].kind).is_equal(GestureEvent.Kind.TAP)
	out.clear()
	rec.touch_down(0, at, 5000)
	rec.advance(5000 + settings.long_press_ms)
	assert_int(rec.take_events(out)).is_equal(1)
	assert_int(out[0].kind).is_equal(GestureEvent.Kind.LONG_PRESS)


func test_a_box_still_selects_after_the_long_press_time() -> void:
	await _show(ScreenSizes.LANDSCAPE[0])
	_rig.box_around(ARMY)
	assert_array(_rig.controller.selection.selected).contains(ARMY)


func _show(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	_rig.reset()


func _select(ids: Array[int]) -> void:
	_rig.controller.selection.set_ids(PackedInt32Array(ids))


## The screen point of the ground tile no row is near, with the camera aimed at it.
func _ground_screen() -> Vector2:
	var world: Vector2 = Rig.tile_px(Rig.GROUND.x, Rig.GROUND.y)
	_rig.aim(world)
	return _rig.camera.world_to_screen(world)


func _types() -> Array[int]:
	var types: Array[int] = []
	for command: Command in _rig.sent:
		types.append(command.type)
	return types


## `command`'s point (milli-tiles) is the ground under screen point `at`, within 2 milli-tiles.
func _assert_point(command: Command, at: Vector2, note: String) -> void:
	var want: Vector2i = IsoProjection.px_to_ground(_rig.camera.screen_to_world(at))
	assert_int(absi(command.target_x - want.x)).override_failure_message(note).is_less_equal(2)
	assert_int(absi(command.target_y - want.y)).override_failure_message(note).is_less_equal(2)
