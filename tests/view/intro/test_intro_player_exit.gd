extends GdUnitTestSuite
## IntroPlayer (ADR 0043 section 2, plan P521): skip, Back, the drive, the open-out, the reduced
## fade, the blocker over the faded menu and the production hand-over, on the fakes of IntroRig.

const MENU_PATH: String = "res://scenes/menu/main_menu.tscn"
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const AdConsentSnapshot: GDScript = preload("res://tests/support/ad_consent_snapshot.gd")

var _rig: IntroRig = IntroRig.new()
var _size: Vector2 = Vector2(ScreenSizes.ALL[0])
var _window_size_before: Vector2i
## The hand-over's real menu asks the AdService autoload for consent; put its answer back after.
var _consent: Dictionary[StringName, Variant] = {}


func before() -> void:
	_window_size_before = get_window().size


## The real main menu is built now: its ad band wants the window and the UI profile to agree.
func before_test() -> void:
	# The hand-over opens the real main menu, whose first-launch offer would start Basics on a save
	# with no play history (P544): this save has some, so no lesson and no match scene starts.
	PrefsRig.begin()
	_consent = AdConsentSnapshot.take()
	SaveService.set_section(&"progress", {"xp": 10})
	var profile: UiMetrics = _profile_with_window(Vector2i(_size))
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	_rig.setup(self, load(MENU_PATH) as PackedScene, _size)


func after_test() -> void:
	_rig.teardown(self)
	PrefsRig.end()
	AdConsentSnapshot.restore(_consent)
	UiStateGuard.restore(get_window(), _window_size_before)  # Per test, not only at the end.


func test_a_failed_load_does_not_hang_and_leaves_the_still_frame() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish(IntroLoader.State.FAILED)
	_rig.loader.scene = null
	_rig.at(player, 0)
	assert_bool(player.is_loaded()).is_true()
	_rig.at(player, 700)
	assert_array(_rig.loader.taken).contains([MENU_PATH])
	_rig.at(player, 800)  # Said once: the still frame and the full bar stay.
	assert_array(_rig.logs).is_equal(["boot_error: %s did not load" % MENU_PATH])
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	assert_float(player.bar_fill.size.x).is_equal(float(player.settings.bar_rect.size.x))
	assert_array(_rig.host.get_children()).is_empty()


func test_skip_before_loading_ends_the_motion_but_not_the_intro() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.at(player, 0)
	player.skip()
	_rig.at(player, 100)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	for flare: TextureRect in player.flares:
		assert_float(flare.modulate.a).is_equal(0.0)
	_rig.loader.finish()
	_rig.at(player, 200)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_skip_after_loading_opens_out_before_min_ms() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 100)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)
	player.skip()
	_rig.at(player, 120)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_a_touch_and_back_skip() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.at(player, 0)
	TouchEvents.press(get_viewport(), 0, Vector2(100.0, 100.0))
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	var other: IntroPlayer = _rig.make(self, _size)
	other.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_int(other.phase).is_equal(IntroPlayer.Phase.SETTLED)


## SP2b: the picture drifts from the still frame's place along the axis Cover leaves room on, never
## more than `drift_ratio` of its side, so it covers the screen all the time; the flares flicker.
func test_the_drive_drifts_the_picture_and_flickers_the_flares() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.at(player, 0)
	var start: Vector2 = player.picture.position
	_rig.at(player, 400)
	assert_that(player.picture.position).is_not_equal(start)
	var lit: float = 0.0
	for flare: TextureRect in player.flares:
		lit = maxf(lit, flare.modulate.a)
	assert_float(lit).is_greater(0.0)
	var most: float = player.settings.drift_ratio * player.settings.keyart_side
	for screen: Vector2i in ScreenSizes.ALL:
		var area: Vector2 = Vector2(screen)
		player.apply_layout(area, Rect2(Vector2.ZERO, area))
		_rig.at(player, 2999)
		var shown: Rect2 = Rect2(
			player.picture.position, player.picture.size * player.picture.scale.x
		)
		(
			assert_bool(shown.encloses(Rect2(Vector2.ZERO, area)))
			. override_failure_message(str(screen))
			. is_true()
		)
		var centred: Vector2 = (area - shown.size) / 2.0
		assert_float((centred - player.picture.position).length()).is_less_equal(
			most * player.picture.scale.x + 0.01
		)


func test_open_out_reaches_the_menu_and_logs_boot_ms() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	var got: Array[Node] = []
	player.finished.connect(func(menu: Node) -> void: got.append(menu))
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 600)
	assert_int(_rig.host.get_child_count()).is_equal(2)  # The menu and the blocker above it.
	var menu: Control = _rig.host.get_child(0) as Control
	assert_str(menu.scene_file_path).is_equal(MENU_PATH)
	assert_float(menu.modulate.a).is_equal(0.0)
	var fit: float = player.picture.scale.x
	_rig.at(player, 800)
	assert_float(player.picture.scale.x).is_greater(fit)
	assert_float(player.bar_fill.modulate.a).is_equal(0.0)
	assert_float(menu.modulate.a).is_between(0.0, 1.0)
	_rig.at(player, 1000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DONE)
	assert_float(menu.modulate.a).is_equal(1.0)
	assert_array(got).is_equal([menu])
	assert_array(_rig.logs).is_equal(["boot_ms=1000 splash_first_frame_ms=0"])


## Plan row SP3: the line also says when the first frame came, on the clock's own zero (engine
## start), so the phone and the web console show how long the boot splash stood.
func test_the_boot_line_says_when_the_first_frame_came() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish()
	_rig.at(player, 1234)
	_rig.at(player, 1234 + 600)
	_rig.at(player, 1234 + 1000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DONE)
	assert_array(_rig.logs).is_equal(["boot_ms=1000 splash_first_frame_ms=1234"])


func test_reduced_effects_fade_without_the_drive() -> void:
	var player: IntroPlayer = _rig.make(self, _size, true)
	_rig.loader.finish()
	_rig.at(player, 0)
	var start: Vector2 = player.picture.position
	_rig.at(player, 300)
	assert_that(player.picture.position).is_equal(start)
	for flare: TextureRect in player.flares:
		assert_float(flare.modulate.a).is_equal(0.0)
	_rig.at(player, 600)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.FADE)
	var menu: Control = _rig.host.get_child(0) as Control
	_rig.at(player, 725)
	assert_float(menu.modulate.a).is_equal_approx(0.5, 0.01)
	assert_that(player.picture.position).is_equal(start)
	_rig.at(player, 850)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DONE)
	assert_array(_rig.logs).is_equal(["boot_ms=850 splash_first_frame_ms=0"])


func test_the_loads_beside_the_menu_are_taken_and_a_null_is_ignored() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 600)
	for path: String in player.settings.load_paths:
		assert_array(_rig.loader.taken).contains([path])
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_back_in_the_intro_does_not_quit_the_app() -> void:
	_rig.make(self, _size)
	assert_bool(get_tree().quit_on_go_back).is_false()


func test_a_click_skips_too() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.at(player, 0)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	player._input(click)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)


## A turn during the intro keeps the drift where it got to (no snap back) and covers the new size.
func test_apply_layout_after_a_drive_keeps_the_drift_and_covers_the_screen() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.at(player, 0)
	_rig.at(player, 1500)
	var area: Vector2 = Vector2(ScreenSizes.ALL[3])
	player.apply_layout(area, Rect2(Vector2.ZERO, area))
	var side: float = float(player.settings.keyart_side)
	var fit: float = maxf(area.x, area.y) / side
	var centred: Vector2 = (area - Vector2.ONE * side * fit) / 2.0
	assert_that(player.picture.position).is_not_equal(centred)
	var shown: Rect2 = Rect2(player.picture.position, Vector2.ONE * side * fit)
	assert_bool(shown.encloses(Rect2(Vector2.ZERO, area))).is_true()


## Headless gui routing is not trusted to reach a button, so the guard is also checked as structure:
## the blocker stands above the menu, takes every touch (STOP) and covers the host.
func _press_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		get_viewport().push_input(event)


func test_the_menu_takes_no_touch_while_the_intro_opens_out() -> void:
	var button: Button = auto_free(Button.new()) as Button
	var scene: PackedScene = PackedScene.new()
	scene.pack(button)
	_rig.loader.scene = scene
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 600)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	var menu: Button = _rig.host.get_child(0) as Button
	menu.position = Vector2(10.0, 10.0)
	menu.size = Vector2(300.0, 200.0)
	menu.pressed.connect(func() -> void: _rig.presses += 1)
	var blocker: Control = _rig.host.get_child(1) as Control
	assert_int(blocker.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	assert_that(blocker.size).is_equal(_rig.host.size)
	_press_at(Vector2(50.0, 50.0))
	await get_tree().process_frame
	assert_int(_rig.presses).is_equal(0)
	_rig.at(player, 1000)
	await get_tree().process_frame
	assert_bool(is_instance_valid(blocker)).is_false()


func test_the_production_hand_over_makes_the_menu_the_current_scene() -> void:
	var previous: Node = get_tree().current_scene
	var boot: IntroPlayer = (load("res://scenes/boot.tscn") as PackedScene).instantiate()
	boot.clock = func() -> int: return _rig.now
	boot.loader = _rig.loader
	boot.consent = _rig.instant_consent
	boot.log_line = func(text: String) -> void: _rig.logs.append(text)
	var fired: Array[Node] = []
	boot.finished.connect(func(menu: Node) -> void: fired.append(menu))
	get_tree().root.add_child(boot)
	_rig.loader.finish()
	_rig.at(boot, 0)
	_rig.at(boot, 1200)  # The real settings: the bar runs full (P898's minimum fill)...
	_rig.at(boot, 1400)  # ...holds, and the open-out starts.
	_rig.at(boot, 1800)
	_rig.at(boot, 1900)
	assert_int(fired.size()).is_equal(1)
	var menu: Node = fired[0]
	assert_object(get_tree().current_scene).is_same(menu)
	await get_tree().process_frame
	assert_bool(is_instance_valid(boot)).is_false()
	assert_bool(menu.get_parent() == get_tree().root).is_true()
	get_tree().current_scene = previous
	menu.free()


func test_back_during_the_open_out_does_not_reach_the_menu() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 600)
	var stack: MenuStack = _rig.host.get_child(0).get_node("MenuStack") as MenuStack
	assert_bool(stack.back_enabled).is_false()
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_rig.at(player, 700)
	await get_tree().process_frame  # The stack defers its back().
	assert_bool(stack.is_asking_to_quit()).is_false()
	_rig.at(player, 1000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DONE)
	assert_bool(stack.back_enabled).is_true()
	assert_bool(stack.is_asking_to_quit()).is_false()


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null


## The hand-over opens the real main menu, which asks AudioService for its music: a 1.5 s
## crossfade on the autoload, in real time. `IntroRig.teardown` stops it, so it does not outlive
## the suite and free its Tween objects in whatever suite runs next (B7: that moved the object
## count in test_building_collapse's flat-count window).
func test_teardown_leaves_no_music_tween_running_on_the_autoload() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.at(player, 0)
	player.skip()
	_rig.loader.finish()
	_rig.at(player, 200)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	_rig.teardown(self)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(get_tree().get_processed_tweens().size()).is_equal(0)
