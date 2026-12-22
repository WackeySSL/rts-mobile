extends GdUnitTestSuite
## Taps on an enemy gun building close to another building or a defender (row 269), through the real
## TouchInput and PlayerController in the main scene, with the real pictures, at 1280x720 (desktop),
## 1080x2400 and 2400x1080 (the 6-inch phone both ways) and at every zoom level: with an own tank
## selected the tap attacks the gun wherever it can be seen, whoever stands beside it; a tap on the
## picture of the building in front or on the defender still attacks that; with nothing selected the
## building in front is selected, as before.
## On a 32 x 32 map: player 1's Headquarters (id 1) and light tank (id 2); player 2's Headquarters
## (id 3, 3x3 at tiles 20-22 by 20-22), its Rail Battery behind it (id 4, tile (20, 18): one tile
## off the Headquarters' north side, its whole shape inside the Headquarters' silhouette, beside the
## roof) and a rifle squad (id 5, tile (21, 18), beside the gun). The runner is paused: nobody moves
## or fires.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PROFILES: Array[StringName] = [&"desktop", &"android_6in_portrait", &"android_6in"]
const SPAWNS: Array[Array] = [
	[1, "headquarters", 2, 2],
	[1, "light_tank", 8, 8],
	[2, "renew_hq", 20, 20],
	[2, "renew_defence", 20, 18],
	[2, "renew_rifle", 21, 18],
]
const TANK: int = 2
const ENEMY_HQ: int = 3
const GUN: int = 4
const DEFENDER: int = 5

var _window_size_before: Vector2i
var _camera: RtsCamera
var _touch: TouchInput
var _controller: PlayerController
var _now_ms: int = 0
var _sent: Array[Command] = []


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	var spawns: Array[SpawnDef] = []
	for entry: Array in SPAWNS:
		spawns.append(Rig.spawn(entry[0], entry[1], entry[2], entry[3]))
	var main: Node2D = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	var runner: MatchRunner = main.get_node("MatchRunner")
	runner.scenario = Rig.scenario(spawns)
	add_child(main)
	await await_idle_frame()
	runner.paused = true
	_camera = main.get_node("Camera")
	_touch = main.get_node("TouchInput")
	_controller = main.get_node("PlayerController")
	Rig.see(runner.snapshot, 1, [Vector2i(21, 21), Vector2i(20, 18), Vector2i(21, 18)])
	_now_ms = 0
	_sent.clear()
	_touch.clock = func() -> int: return _now_ms
	_controller.command_sink = func(command: Command) -> void: _sent.append(command)


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_with_a_tank_selected_a_tap_on_the_gun_attacks_the_gun_behind_a_building() -> void:
	await _on_every_screen(
		func(note: String) -> void:
			var snap: PickSnapshot = _snapshot()
			var at: Vector2 = snap.building_middle(snap.building_ids.find(GUN))
			# The case is the reported one: the building in front claims this point too.
			var front: int = Picker.pick_building(snap, at, 1, false, 0.0)
			assert_int(snap.building_ids[front]).override_failure_message(note).is_equal(ENEMY_HQ)
			assert_bool(snap.is_picture(front, at)).override_failure_message(note).is_false()
			_assert_tap_attacks(at, GUN, note)
	)


func test_the_attack_mark_lies_on_the_gun_and_a_double_tap_attacks_it_twice() -> void:
	await _on_every_screen(
		func(note: String) -> void:
			var snap: PickSnapshot = _snapshot()
			var gun: int = snap.building_ids.find(GUN)
			_tap(snap.building_middle(gun), true)
			var orders: Array[int] = []
			for command: Command in _sent:
				assert_int(command.type).override_failure_message(note).is_equal(
					Command.Type.ATTACK
				)
				orders.append(command.target_id)
			assert_array(orders).override_failure_message(note).is_equal([GUN, GUN])
			var ground: Vector2 = _camera.screen_to_world(snap.building_centres[gun])
			var marks: int = 0
			for mark: MoveMarkerLayer.Mark in _controller.marker_layer.get_children():
				if mark.visible:
					marks += 1
					assert_vector(mark.position).override_failure_message(note).is_equal_approx(
						ground, Vector2(0.05, 0.05)
					)
			assert_int(marks).override_failure_message(note).is_greater(0)
	)


func test_a_tap_on_the_building_in_front_still_attacks_that_building() -> void:
	await _on_every_screen(
		func(note: String) -> void:
			var snap: PickSnapshot = _snapshot()
			var hq: int = snap.building_ids.find(ENEMY_HQ)
			_assert_tap_attacks(snap.building_centres[hq], ENEMY_HQ, note)
			# Its roof inside the gun's own shape: the gun is hidden there.
			var gun: int = snap.building_ids.find(GUN)
			var half: Vector2 = snap.building_half[gun]
			var roof: Vector2 = Vector2.INF
			for step: int in 40:
				var at: Vector2 = (
					snap.building_centres[gun] - half * Vector2(1.0 - step * 0.05, 0.0)
				)
				if roof == Vector2.INF and snap.is_picture(hq, at):
					roof = at
			assert_bool(roof.is_finite()).override_failure_message(note).is_true()
			_assert_tap_attacks(roof, ENEMY_HQ, note)
	)


func test_a_tap_on_the_defender_beside_the_gun_still_attacks_the_defender() -> void:
	await _on_every_screen(
		func(note: String) -> void:
			var snap: PickSnapshot = _snapshot()
			_assert_tap_attacks(snap.screen_pos[snap.ids.find(DEFENDER)], DEFENDER, note)
	)


func test_with_nothing_selected_the_building_in_front_is_selected_as_before() -> void:
	await _on_every_screen(
		func(note: String) -> void:
			_controller.selection.clear()
			var snap: PickSnapshot = _snapshot()
			_tap(snap.building_middle(snap.building_ids.find(GUN)))
			assert_array(_controller.selection.selected).override_failure_message(note).is_equal(
				[ENEMY_HQ]
			)
			assert_array(_sent).override_failure_message(note).is_empty()
	)


## Runs `check` at each profile and zoom level, the tank selected and the gun at the view's centre.
func _on_every_screen(check: Callable) -> void:
	for profile_name: StringName in PROFILES:
		var profile: UiMetrics = UiProfiles.by_name(profile_name)
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await await_idle_frame()
		for zoom: float in _controller.settings.zoom_levels:
			_camera.zoom = Vector2(zoom, zoom)
			_camera.centre_on(IsoProjection.cell_centre_px(20, 18))
			_controller.selection.set_ids(PackedInt32Array([TANK]))
			_sent.clear()
			check.call("%s zoom %s" % [profile_name, zoom])


func _snapshot() -> PickSnapshot:
	var snap: PickSnapshot = PickSnapshot.new()
	_controller.fill_pick(snap)
	return snap


func _assert_tap_attacks(at: Vector2, id: int, note: String) -> void:
	_sent.clear()
	_tap(at)
	assert_array(_sent).override_failure_message(note).has_size(1)
	if _sent.size() == 1:
		assert_int(_sent[0].type).override_failure_message(note).is_equal(Command.Type.ATTACK)
		assert_int(_sent[0].target_id).override_failure_message(note).is_equal(id)


## A finger down and up at `at` (base px), then a pause past the double-tap time; `twice` taps again
## inside the double-tap time first.
func _tap(at: Vector2, twice: bool = false) -> void:
	for tap_count: int in 2 if twice else 1:
		TouchEvents.press(get_viewport(), 0, at)
		_now_ms += 50
		_touch._process(0.0)
		TouchEvents.release(get_viewport(), 0, at)
		_now_ms += 100 if twice and tap_count == 0 else 1000
