extends GdUnitTestSuite
## The look of each effect in time (plan P44b, assets/art/STYLE.md "Combat effects"): the alpha
## and the size of a flash, a tracer, a puff, a burst and a fade at their ages, the tracer's width
## in dp at every zoom on the six screens (1280x720, 2400x1080 and 2048x1536, each held both ways),
## and the atlas regions. The events and the ring are in test_effects_layer.gd. An effect is born
## at clock 0 and a case moves the fake clock to its age and plans a frame; the numbers are
## STYLE.md's, written out here and not read from the layer.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const Rig: GDScript = preload("res://tests/view/support/effects_rig.gd")
const ATLAS_PATH: String = "res://assets/art/svg/fx/effects_atlas.svg"
const ALPHA_TOL: float = 0.0001
const SIZE_TOL: float = 0.001
const CODE_TOL: float = 0.003  ## The alpha is a byte of the vertex colour.
## The six screens (ScreenSizes.ALL, entry by entry), each with its profile and the base px of one
## dp on it. A screen held upright has the dp of the same screen held flat (ADR 0015 section 2).
const SCREENS: Array[Array] = [
	[ScreenSizes.LANDSCAPE[0], &"desktop", 1.0],
	[ScreenSizes.LANDSCAPE[1], &"android_6in", 1.75],
	[ScreenSizes.LANDSCAPE[2], &"web_tablet", 1.25],
	[ScreenSizes.PORTRAIT[0], &"desktop_portrait", 1.0],
	[ScreenSizes.PORTRAIT[1], &"android_6in_portrait", 1.75],
	[ScreenSizes.PORTRAIT[2], &"web_tablet_portrait", 1.25],
]
## A window that is none of the six screens, so a change to any of them is a change.
const ODD_SIZE: Vector2i = Vector2i(1000, 700)
const ZOOMS: Array[float] = [0.75, 1.0, 1.5]

var _window_size_before: Vector2i
var _now_ms: int = 0
var _runner: MatchRunner
var _layer: EffectsLayer


func before() -> void:
	var leaks: Array[String] = UiStateGuard.leaks(get_tree())
	(
		assert_array(leaks)
		. override_failure_message("an earlier suite leaked UI state: %s" % [leaks])
		. is_empty()
	)
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	UiScale.set_override(UiProfiles.by_name(&"android_6in"))  # 1 dp is 1.75 px.
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.battle()
	_runner.start()
	_make_layer()


func after_test() -> void:
	UiScale.clear_override()
	CommandQueue.clear()


func test_a_flash_holds_full_alpha_for_40_ms_then_fades_to_nothing_at_100_ms() -> void:
	# The muzzle flash is a halo and a core in shader modes (P888); its times are the data's
	# (`muzzle_hold_ms` 40, `muzzle_life_ms` 100, STYLE.md) on match time. The core's alpha is the
	# curve itself (share 1), the halo's the curve times its share.
	assert_int(_layer.life.muzzle_hold_ms).is_equal(40)
	assert_int(_layer.life.muzzle_life_ms).is_equal(100)
	_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(5000, 9000), _weapon(&"tank_cannon")))
	for case: Array in [[0, 1.0], [40, 1.0], [41, 59.0 / 60.0], [70, 0.5], [99, 1.0 / 60.0]]:
		_at(case[0])
		assert_int(_layer.quad_count()).is_equal(0)  # No sprite.
		assert_int(_layer.flashes.count()).is_equal(2)
		assert_float(_layer.flashes.code(1).a).is_equal_approx(case[1], CODE_TOL)
		var halo: float = case[1] * _layer.life.muzzle_halo.y
		assert_float(_layer.flashes.code(0).a).is_equal_approx(halo, CODE_TOL)
		var side: float = 32.0 * _layer.life.muzzle_halo.x  # No growth.
		assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(side, SIZE_TOL)
	_at(100)
	assert_int(_layer.flashes.count()).is_equal(0)


func test_an_impact_flash_holds_20_ms_and_is_gone_at_80_ms() -> void:
	assert_int(_layer.life.impact_flash_hold_ms).is_equal(20)
	assert_int(_layer.life.impact_flash_life_ms).is_equal(80)
	_deliver(Rig.impact(Vector2i(5000, 5000), _weapon(&"tank_cannon")))
	for case: Array in [[0, 1.0], [20, 1.0], [50, 0.5], [79, 1.0 / 60.0]]:
		_at(case[0])
		assert_int(_layer.flashes.count()).is_equal(2)
		assert_float(_layer.flashes.code(1).a).is_equal_approx(case[1], CODE_TOL)
	_at(80)
	assert_int(_layer.flashes.count()).is_equal(0)
	assert_int(_layer.quad_count()).is_equal(1)  # The dust lives on.


func test_a_tracer_fades_colour_by_a_and_outline_by_a_squared_over_120_ms() -> void:
	_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), _weapon(&"rifle")))
	_at(0)
	var width: float = _layer.line_width(1)
	for age: int in [0, 30, 60, 90, 119]:
		_at(age)
		var fade: float = 1.0 - age / 120.0  # a, from 1 to 0 over 120 ms.
		assert_int(_layer.line_count()).is_equal(2)
		assert_float(_layer.line_color(1).a).is_equal_approx(fade, ALPHA_TOL)
		assert_float(_layer.line_color(0).a).is_equal_approx(fade * fade, ALPHA_TOL)
		assert_float(_layer.line_color(1).r).is_equal_approx(Color("FFD84D").r, ALPHA_TOL)
		assert_float(_layer.line_color(0).r).is_equal_approx(Color("1C2127").r, ALPHA_TOL)
		assert_float(_layer.line_width(1)).is_equal_approx(width, SIZE_TOL)  # It fades, not thins.
	_at(120)
	assert_int(_layer.line_count()).is_equal(0)


func test_a_puff_fades_from_birth_by_500_ms_at_one_size() -> void:
	_deliver(Rig.impact(Vector2i(5000, 5000), _weapon(&"tank_cannon")))
	# The dust flipbook swells by itself (P765): the quad keeps its size (80 px of dust at the end),
	# and the alpha (P894: no hold) falls linearly from 1 at birth to 0 at 500 ms.
	for case: Array in [[0, 1.0], [125, 0.75], [250, 0.5], [375, 0.25]]:
		_at(case[0])
		assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, SIZE_TOL)
		assert_float(_layer.quad_alpha(0)).is_equal_approx(case[1], ALPHA_TOL)
	_at(499)
	assert_float(_layer.quad_alpha(0)).is_equal_approx(1.0 / 500.0, ALPHA_TOL)
	_at(500)
	assert_int(_layer.quad_count()).is_equal(0)


func test_a_burst_holds_300_ms_and_fades_by_1400_ms_at_one_size() -> void:
	_deliver(Rig.died(Vector2i(5000, 5000), _type(&"light_tank")))
	for case: Array in [[0, 1.0], [150, 1.0], [300, 1.0], [850, 0.5]]:
		_at(case[0])
		assert_float(Rig.target_width(_layer, 0)).is_equal_approx(80.0, SIZE_TOL)
		assert_float(_layer.quad_alpha(0)).is_equal_approx(case[1], ALPHA_TOL)
	_at(1399)
	assert_float(_layer.quad_alpha(0)).is_equal_approx(1.0 / 1100.0, ALPHA_TOL)
	_at(1400)
	assert_int(_layer.quad_count()).is_equal(0)


func test_an_infantry_fade_keeps_24_px_and_goes_from_0_7_to_nothing_over_700_ms() -> void:
	_deliver(Rig.died(Vector2i(5000, 5000), _type(&"rifle_squad")))
	for case: Array in [[0, 0.7], [350, 0.35], [525, 0.175], [699, 0.7 / 700.0]]:
		_at(case[0])
		assert_float(_layer.quad_alpha(0)).is_equal_approx(case[1], ALPHA_TOL)
		assert_float(_layer.quad_rect(0).size.x).is_equal_approx(24.0, SIZE_TOL)  # No growth.
	_at(700)
	assert_int(_layer.quad_count()).is_equal(0)


func test_a_flash_is_drawn_over_the_effects_that_are_older_than_it() -> void:
	# The plan is oldest first and a quad is painted over the ones before it.
	_deliver(Rig.died(Vector2i(5000, 5000), _type(&"light_tank")))
	_now_ms = 50
	_deliver(Rig.impact(Vector2i(5000, 5000), _weapon(&"rocket")))
	_now_ms = 80
	_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(5000, 9000), _weapon(&"tank_cannon")))
	_now_ms = 70  # Every one is born at its tick's time; the impact's flash lives to 80 ms.
	_layer._process(0.0)
	assert_int(_layer.quad_count()).is_equal(2)
	var page: FxPage = FxPage.shared()
	# The burst's smoke, the oldest, then the rocket's dust: the cells of their strips.
	assert_that(_layer.quad_region(0)).is_equal(page.frame_region(&"explosion_smoke", 0))
	# The dust lives 500 ms since P894: 70 ms old here, so its third cell (one per 31 ms).
	assert_that(_layer.quad_region(1)).is_equal(page.frame_region(&"dust", 2))
	# The burst's fireball (P773), the impact's flash, then the muzzle flash, the newest, in shader
	# modes (halo and core each).
	assert_int(_layer.flashes.count()).is_equal(5)
	assert_int(FxShade.mode_of(_layer.flashes.code(0))).is_equal(FxShade.Mode.FIREBALL)
	assert_float(_layer.flashes.rect(1).size.x).is_equal_approx(112.0 * 0.45, SIZE_TOL)
	assert_float(_layer.flashes.rect(3).size.x).is_equal_approx(
		32.0 * _layer.life.muzzle_halo.x, SIZE_TOL
	)


## The table pairs each profile with a size by position: it stays in step with the shared list.
func test_the_screens_are_the_six_sizes_of_the_shared_list_with_their_profiles() -> void:
	var sizes: Array[Vector2i] = []
	for screen: Array in SCREENS:
		sizes.append(screen[0])
		var profile: UiMetrics = UiProfiles.by_name(screen[1])
		assert_that(profile.window_size).override_failure_message(str(screen[1])).is_equal(
			screen[0]
		)
	assert_array(sizes).is_equal(ScreenSizes.ALL)


func test_the_tracer_keeps_its_dp_width_at_every_zoom_on_every_screen() -> void:
	var camera: RtsCamera = auto_free(RtsCamera.new())
	add_child(camera)
	for screen: Array in SCREENS:
		get_window().size = screen[0]
		UiScale.set_override(UiProfiles.by_name(screen[1]))
		assert_float(UiScale.base_px_per_dp()).is_equal_approx(screen[2], ALPHA_TOL)
		_make_layer()  # It reads the dp that is in force when it enters the tree.
		for zoom: float in ZOOMS:
			camera.zoom = Vector2(zoom, zoom)
			await await_idle_frame()
			_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
			_now_ms = 0
			_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), _weapon(&"rifle")))
			_layer._process(0.0)
			var note: String = "%s zoom %s" % [screen[1], zoom]
			# 1.5 dp of colour over 3.5 dp of outline, in world px: a dp is px per dp over zoom.
			(
				assert_float(_layer.line_width(1) * zoom)
				. override_failure_message("colour pass, " + note)
				. is_equal_approx(1.5 * screen[2], SIZE_TOL)
			)
			(
				assert_float(_layer.line_width(0) * zoom)
				. override_failure_message("outline pass, " + note)
				. is_equal_approx(3.5 * screen[2], SIZE_TOL)
			)
			# The flash is 16 world px whatever the screen and the zoom: it grows with the map.
			var halo: float = 16.0 * _layer.life.muzzle_halo.x
			assert_float(_layer.flashes.rect(0).size.x).is_equal_approx(halo, SIZE_TOL)


func test_one_layer_follows_the_dp_when_the_window_changes_under_it() -> void:
	# The tracer's width in dp has to follow the window of a running match (a resize, or the turn
	# of the phone, ADR 0015): one layer stays through all six screens and reads the dp again.
	get_window().size = ODD_SIZE  # None of the six, so each change below is one.
	await await_idle_frame()
	_make_layer()  # On the android_6in profile of before_test, 1.75 px per dp.
	for screen: Array in SCREENS:
		UiScale.set_override(UiProfiles.by_name(screen[1]))
		get_window().size = screen[0]
		await await_idle_frame()  # size_changed: the layer reads the dp again.
		_runner.snapshot.tick += 60  # 4 s of match time: the effects before are gone.
		_now_ms = 0
		_deliver(Rig.shot(Vector2i(5000, 5000), Vector2i(9000, 5000), _weapon(&"rifle")))
		_layer._process(0.0)
		var note: String = "%s, %s px per dp" % [screen[1], screen[2]]
		(
			assert_float(_layer.line_width(1))
			. override_failure_message("colour pass, " + note)
			. is_equal_approx(1.5 * screen[2], SIZE_TOL)
		)
		(
			assert_float(_layer.line_width(0))
			. override_failure_message("outline pass, " + note)
			. is_equal_approx(3.5 * screen[2], SIZE_TOL)
		)


func test_the_regions_are_the_atlas_table_of_style_md_and_lie_inside_the_atlas() -> void:
	var atlas: Texture2D = load(ATLAS_PATH)
	assert_that(atlas.get_size()).is_equal(Vector2(176, 84))  # Import scale 0.5 of 352x168.
	var regions: Array[Rect2] = [Rect2(0, 0, 80, 80), Rect2(84, 0, 56, 56), Rect2(144, 0, 32, 32)]
	assert_array(EffectsLayer.REGIONS).is_equal(regions)
	assert_that(EffectsLayer.BURST).is_equal(regions[0])
	assert_that(EffectsLayer.PUFF).is_equal(regions[1])
	assert_that(EffectsLayer.FLASH).is_equal(regions[2])
	assert_str(FxPage.EFFECTS_ART).is_equal(ATLAS_PATH)  # The page cuts the regions from it.
	var image: Image = atlas.get_image()
	for region: Rect2 in regions:
		assert_bool(Rect2(Vector2.ZERO, atlas.get_size()).encloses(region)).is_true()
		var centre: Vector2i = Vector2i(region.get_center())
		assert_float(image.get_pixelv(centre).a).is_greater(0.9)  # Ink at the centre of a quad.


## A layer on the fake clock and out of the frame loop; the old one goes. It reads the dp that is
## in force now.
func _make_layer() -> void:
	if is_instance_valid(_layer):
		_layer.free()
	_now_ms = 0
	_layer = auto_free(EffectsLayer.new())
	_layer.runner = _runner
	# Match time (P752): effects are born at their tick's time; `_now_ms` counts from there.
	_layer.clock = func() -> int: return int(LifeClock.tick_ms(_runner.snapshot.tick)) + _now_ms
	add_child(_layer)
	_layer.set_process(false)


## Delivers `events` as the events of a tick, the way the runner does.
func _deliver(events: PackedInt32Array) -> void:
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)


## The effects of the last tick `age` ms after they were born (at clock 0), planned.
func _at(age: int) -> void:
	_now_ms = age
	_layer._process(0.0)


func _weapon(weapon_id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(weapon_id)


func _type(type_id: StringName) -> int:
	return _runner.snapshot.type_ids.find(type_id)
