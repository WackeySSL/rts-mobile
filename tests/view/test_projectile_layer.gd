# gdlint: ignore=max-public-methods
extends GdUnitTestSuite
## What ProjectileLayer plans and draws (plan P44a, assets/art/STYLE.md "Combat effects", ADR 0012
## sections 3 and 6, plan P882): a live slot of the published snapshot as one page quad at the lerp
## of its two positions, projected and lifted to its weapon's muzzle height. A missile (a weapon of
## `LifeSettings.proj_kind[weapon_ids[proj_weapon]]`, its width by `proj_px`) shows the baked frame
## (`proj/<kind>/<NN>`) of the 16 headings that its move points to, turned by the remainder; every
## other weapon with a projectile is a shell with no body: a hot streak (P886, `ShellStreak`, its
## own suite is test_shell_streak.gd) and its plan is read here; a new slot
## (its `proj_id` differs from `prev_proj_id`) not drawn in its tick. Pixels cannot be read
## headless, so the tests read the layer's plan (`active_count`, `quad_*`), which `_draw` paints
## one for one (`drawn_count`), and the draw test reads the script.
## Exact cases write slots into the published snapshot, which ADR 0012 section 3 allows in SYNC
## mode; the others run the real sim: two light tanks 3 tiles apart on open grass fire at each other
## (flight time ceil(3000 / 600) = 5 ticks). The runner is not in the tree, so only the calls here
## move time: runner._process() moves the interpolation clock (a 1/60 s frame is alpha 0.25) and
## layer._process() draws a frame.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const SCRIPT_PATH: String = "res://game/view/ProjectileLayer.gd"
const ATLAS_PATH: String = "res://assets/art/svg/fx/effects_atlas.svg"
const MAIN_SCENE: String = "res://scenes/main.tscn"
## The size that the effects atlas keeps (typed again so a wrong file fails), and the regions where
## the rocket (84,72,36,12; P882) and the shell pill (84,60,16,8; P886) were: both are clear now.
const ATLAS_SIZE: Vector2 = Vector2(176.0, 84.0)
const RETIRED: Rect2i = Rect2i(84, 72, 36, 12)
const RETIRED_SHELL: Rect2i = Rect2i(84, 60, 16, 8)
const HEADINGS: int = 16
## A heading frame is a 16th of a turn: the move is off its frame's heading by half a step at most
## on the grid (11.25 degrees). On the screen the 2:1 projection stretches an angle by up to 2
## (the singular values of the projection are 2.83 and 1.41), so the turn is at most 22.5 degrees.
const GRID_REMAINDER: float = 11.25
const SCREEN_REMAINDER: float = 22.5
## The weapons drawn as a missile body and the kind of each (typed again from the plan).
const KIND_OF: Dictionary[StringName, StringName] = {
	&"breaker_rocket": &"breaker_missile",
	&"rocket": &"wildcatter_rocket",
}
## The weapons with a projectile that are shells (typed again).
const SHELL_WEAPONS: Array[StringName] = [
	&"tank_cannon",
	&"heavy_cannon",
	&"turret_gun",
	&"redoubt_gun",
	&"artillery_gun",
	&"arcline_gun",
	&"burst_stack_gun",
	&"sky_needle_gun",
]
const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const FRAME_QUARTER: float = 1.0 / 60.0  ## Seconds: a quarter of a 15 Hz tick.
## The height a shell flies at, the muzzle height of its weapon in world px above the ground point
## (ADR 0023 section 2; `SpriteLift`, test_sprite_lift.gd), typed again: cannon 14, rocket 13.
const TANK_LIFT: float = 14.0
const ROCKET_LIFT: float = 13.0
const BASE_SIZE: Vector2i = ScreenSizes.LANDSCAPE[0]
## The sizes every screen is tested at: base, 20:9 phone and 4:3 tablet, each held both ways.
const SIZES: Array[Vector2i] = ScreenSizes.ALL
## What each of them shows in base px (stretch canvas_items, aspect expand; a portrait window uses
## the base size 720x1280, ADR 0015 section 2): 1280x720, 1600x720 and 1280x960, then 720x1280,
## 720x1600 and 960x1280.
const VIEWS: Array[Vector2] = [
	Vector2(1280, 720),
	Vector2(1600, 720),
	Vector2(1280, 960),
	Vector2(720, 1280),
	Vector2(720, 1600),
	Vector2(960, 1280),
]
## The lines of ProjectileLayer._draw: the painted count, then for each planned quad the transform
## that places and turns it and, for a missile (a shell has no body), one page quad: its frame,
## centred and `proj_px` wide; then the shells' plain lines under reduced effects.
const DRAW_BODY: Array[String] = [
	"var page: Texture2D = _page.texture()",
	"_drawn = 0",
	"_shadows = 0",
	"var geometry: PackedFloat32Array = _geometry",
	"var kinds: PackedByteArray = _kinds",
	"var frames: PackedByteArray = _frames",
	"for index: int in _quads:",
	"var at: int = index * FLOATS_PER_QUAD",
	"var wide: float = geometry[at + 5]",
	"if wide > 0.0:",
	"var tall: float = wide * IsoProjection.GROUND_FLATTEN",
	"draw_set_transform(Vector2(geometry[at], geometry[at + 4]))",
	"draw_texture_rect_region(",
	"page,",
	"Rect2(-0.5 * wide, -0.5 * tall, wide, tall),",
	"_shadow_on_page,",
	"Color(1.0, 1.0, 1.0, geometry[at + 6])",
	")",
	"_shadows += 1",
	"_trail.paint(self, page)",  # P884: the smoke, over the shadows and under every body.
	"for index: int in _quads:",
	"var at: int = index * FLOATS_PER_QUAD",
	"var kind: int = kinds[index]",
	"draw_set_transform(Vector2(geometry[at], geometry[at + 1]), geometry[at + 2])",
	"if kind != _shell:",
	"draw_texture_rect_region(",
	"page, _rects[kind], _frame_regions[kind * FxPage.PROJ_FRAMES + frames[index]]",
	")",
	"_drawn += 1",
	"if _plain:",
	"shells.paint_plain(self)",
]

var _window_size_before: Vector2i
var _runner: MatchRunner
var _layer: ProjectileLayer


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	get_window().size = BASE_SIZE
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _duel()
	_runner.start()
	_layer = auto_free(ProjectileLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The geometry is the subject, not the fog (test_fog_hiding.gd).
	add_child(_layer)
	_layer.set_process(false)  # Frames come only from _frame().


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()


func test_a_slot_is_drawn_at_the_lerp_of_its_positions_and_shows_the_frame_of_its_move() -> void:
	_missiles()
	_set_slot(3, 11, Vector2i(7000, 24000), Vector2i(10000, 20000))  # Up and to the right.
	_set_slot(5, 12, Vector2i(30000, 4000), Vector2i(27000, 4000))  # Due west.
	_set_slot(9, 13, Vector2i(2000, 1000), Vector2i(2000, 5000))  # Due south.
	_frame()  # Alpha 0: each stands at its previous position.
	assert_int(_layer.active_count()).is_equal(3)
	assert_array(_slots()).is_equal([3, 5, 9])
	assert_vector(_layer.quad_position(0)).is_equal_approx(
		_px(Vector2(7000, 24000), ROCKET_LIFT), _eps()
	)
	_runner._process(FRAME_QUARTER)
	assert_float(_runner.alpha()).is_equal(0.25)
	_frame()
	var expected: Array[Vector2] = [Vector2(7750, 23000), Vector2(29250, 4000), Vector2(2000, 2000)]
	# The three moves: frame 4 (up and to the right, -53 degrees on the grid), 14 (due west, 180) and
	# 10 (due south, 90), and the turn each is left with: none for the two on a frame's own heading.
	var frames: Array[int] = [4, 14, 10]
	var turns: Array[float] = [IsoProjection.screen_angle(3000.0, -4000.0) - _turn_of(4), 0.0, 0.0]
	for index: int in 3:
		var note: String = "quad %d" % index
		assert_vector(_layer.quad_position(index)).override_failure_message(note).is_equal_approx(
			_px(expected[index], ROCKET_LIFT), _eps()
		)
		assert_int(_layer.quad_frame(index)).override_failure_message(note).is_equal(frames[index])
		assert_float(_layer.quad_angle(index)).override_failure_message(note).is_equal_approx(
			turns[index], 0.0001
		)
	_runner._process(FRAME_QUARTER)  # Alpha 0.5.
	_frame()
	assert_vector(_layer.quad_position(0)).is_equal_approx(
		_px(Vector2(8500, 22000), ROCKET_LIFT), _eps()
	)
	assert_vector(_layer.quad_position(1)).is_equal_approx(
		_px(Vector2(28500, 4000), ROCKET_LIFT), _eps()
	)
	_runner._process(FRAME_QUARTER)  # Alpha 0.75: the last frame before the next tick.
	assert_float(_runner.alpha()).is_equal(0.75)
	_frame()
	assert_vector(_layer.quad_position(0)).is_equal_approx(
		_px(Vector2(9250, 21000), ROCKET_LIFT), _eps()
	)
	assert_vector(_layer.quad_position(1)).is_equal_approx(
		_px(Vector2(27750, 4000), ROCKET_LIFT), _eps()
	)
	assert_vector(_layer.quad_position(2)).is_equal_approx(
		_px(Vector2(2000, 4000), ROCKET_LIFT), _eps()
	)


func test_the_drawn_count_is_the_live_slots_that_are_not_new() -> void:
	_set_slot(0, 21, Vector2i(1000, 1000), Vector2i(2000, 1000))  # Live for two ticks: drawn.
	_set_slot(1, 22, Vector2i(1000, 2000), Vector2i(2000, 2000))
	_runner.snapshot.prev_proj_id[1] = 0  # New: the slot was free a tick ago.
	_set_slot(2, 23, Vector2i(1000, 3000), Vector2i(2000, 3000))
	_runner.snapshot.prev_proj_id[2] = 9  # New: another shell had it, freed and launched again.
	_runner.snapshot.prev_proj_id[3] = 24  # Free now, in use before: a shell that just landed.
	_set_slot(4, 25, Vector2i(1000, 5000), Vector2i(2000, 5000), 1)  # An owner 1 shell: drawn.
	_set_slot(500, 26, Vector2i(1000, 6000), Vector2i(2000, 6000))  # The last slot is a slot.
	_frame()
	assert_int(_layer.active_count()).is_equal(3)
	assert_array(_slots()).is_equal([0, 4, 500])
	_set_slot(7, 27, Vector2i(1000, 7000), Vector2i(2000, 7000), 0)  # Owner 0, an armed neutral.
	_frame()
	assert_array(_slots()).is_equal([0, 4, 7, 500])


func test_a_new_slot_is_not_drawn_in_its_tick_and_is_drawn_from_the_next() -> void:
	var shot_tick: int = _run_to(World.Event.SHOT)
	assert_int(shot_tick).is_greater(0)
	var fresh: Array[int] = _new_slots()
	assert_int(fresh.size()).is_greater(0)  # The shell is in the snapshot, with no heading yet.
	_frame()
	assert_int(_layer.active_count()).is_equal(0)  # Nothing else is live: nothing is drawn.
	_runner.run_ticks(1)
	_frame()
	assert_array(_slots()).is_equal(_old_slots())  # Now it has moved once and is drawn.
	assert_int(_layer.active_count()).is_equal(fresh.size())
	var snap: MatchSnapshot = _runner.snapshot
	for index: int in _layer.active_count():
		var slot: int = _layer.quad_slot(index)
		var from: Vector2 = Vector2(snap.prev_proj_x[slot], snap.prev_proj_y[slot])
		var to: Vector2 = Vector2(snap.proj_x[slot], snap.proj_y[slot])
		assert_bool(to != from).is_true()
		# It leaves the muzzle (P896), a barrel off the sim's start, and joins the sim's path.
		assert_float(_layer.quad_position(index).distance_to(_px(from))).is_less(70.0)
		# The cannon's shell is the SHELL quad, turned by the whole screen angle of its move.
		assert_str(_layer.quad_kind(index)).is_equal(&"shell")
		assert_float(_layer.quad_angle(index)).is_equal_approx(
			IsoProjection.screen_angle(to.x - from.x, to.y - from.y), 0.0001
		)


func test_every_tick_of_a_fight_draws_exactly_the_live_slots_that_are_not_new() -> void:
	var saw_new: bool = false
	var saw_drawn: bool = false
	for _tick: int in 60:  # Two volleys: the second one's shells reuse the first one's slots.
		_runner.run_ticks(1)
		_frame()
		saw_new = saw_new or not _new_slots().is_empty()
		saw_drawn = saw_drawn or _layer.active_count() > 0
		assert_array(_slots()).is_equal(_old_slots())
	assert_bool(saw_new).is_true()
	assert_bool(saw_drawn).is_true()


func test_the_tick_a_shell_lands_its_slot_is_free_and_nothing_is_drawn_for_it() -> void:
	var drawn_ticks: Dictionary[int, int] = {}  # Projectile id -> snapshots it was drawn in.
	var landed: int = 0
	for _tick: int in 40:
		_runner.run_ticks(1)
		_frame()
		var snap: MatchSnapshot = _runner.snapshot
		for index: int in _layer.active_count():
			var id: int = snap.proj_id[_layer.quad_slot(index)]
			drawn_ticks[id] = drawn_ticks.get(id, 0) + 1
		var events: PackedInt32Array = snap.events
		for at: int in range(0, events.size(), World.EVENT_STRIDE):
			if events[at] != World.Event.IMPACT:
				continue
			var id: int = events[at + 1]
			assert_bool(snap.proj_id.has(id)).is_false()  # Its slot is free in this snapshot.
			assert_bool(drawn_ticks.has(id)).is_true()  # It was drawn on its way.
			# Launched in tick L (new, not drawn), flying in L + 1 to L + 4, landed in L + 5.
			assert_int(drawn_ticks[id]).is_equal(4)
			landed += 1
	assert_int(landed).is_greater(1)


func test_each_missile_weapon_is_drawn_as_its_kind_and_any_other_as_the_shell() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var names: Array[StringName] = [&"rifle"]  # Index 0: unmapped, today's shell if it has a slot.
	for weapon: StringName in KIND_OF:
		names.append(weapon)
	snap.weapon_ids = names
	for index: int in names.size():
		var row: int = 1000 + index * 1000
		_set_slot(index, 31 + index, Vector2i(1000, row), Vector2i(2000, row), 1, index)
	var past: int = names.size()  # A weapon index past the table: a shell as well.
	_set_slot(past, 99, Vector2i(1000, 1000), Vector2i(2000, 1000), 1, past + 3)
	_frame()
	assert_int(_layer.active_count()).is_equal(names.size() + 1)
	for quad: int in _layer.active_count():
		var slot: int = _layer.quad_slot(quad)
		var weapon: StringName = names[slot] if slot < names.size() else &"past"
		var want: StringName = KIND_OF.get(weapon, &"shell")
		assert_str(_layer.quad_kind(quad)).override_failure_message(weapon).is_equal(want)
	# The weapon is found by its id and not by a fixed index: the same slots, the table reordered.
	var reordered: Array[StringName] = [&"rocket", &"rifle", &"tank_cannon"]
	snap.weapon_ids = reordered
	_frame()
	var drawn: Array[StringName] = []
	for quad: int in _layer.active_count():
		if _layer.quad_slot(quad) < 3:
			drawn.append(_layer.quad_kind(quad))
	assert_array(drawn).is_equal([&"wildcatter_rocket", &"shell", &"shell"])
	var none: Array[StringName] = []
	snap.weapon_ids = none  # No weapon table: every slot is a shell, as before, and nothing fails.
	_frame()
	assert_int(_layer.active_count()).is_equal(names.size() + 1)
	for quad: int in _layer.active_count():
		assert_str(_layer.quad_kind(quad)).is_equal(&"shell")


func test_every_shell_weapon_draws_the_streak_and_none_draws_the_pill() -> void:
	# The cannons and guns have no body since P886: no region, no size, no frame, the whole screen
	# angle of the move, and one planned streak each, heading back along that move.
	var snap: MatchSnapshot = _runner.snapshot
	snap.weapon_ids = SHELL_WEAPONS.duplicate()
	for index: int in SHELL_WEAPONS.size():
		var row: int = 1000 + index * 1000
		_set_slot(index, 31 + index, Vector2i(1000, row), Vector2i(1900, row - 500), 1, index)
	_frame()
	assert_int(_layer.active_count()).is_equal(SHELL_WEAPONS.size())
	assert_int(_layer.shells.count()).is_equal(SHELL_WEAPONS.size())
	for quad: int in _layer.active_count():
		var note: String = SHELL_WEAPONS[_layer.quad_slot(quad)]
		assert_str(_layer.quad_kind(quad)).override_failure_message(note).is_equal(&"shell")
		assert_bool(_layer.quad_region(quad).has_area()).override_failure_message(note).is_false()
		assert_vector(_layer.quad_size(quad)).override_failure_message(note).is_equal(Vector2.ZERO)
		assert_int(_layer.quad_frame(quad)).override_failure_message(note).is_equal(0)
		assert_float(_layer.quad_angle(quad)).override_failure_message(note).is_equal_approx(
			IsoProjection.screen_angle(900.0, -500.0), 0.0001
		)
		assert_bool(_layer.shells.part_drawn(quad, ShellStreak.Part.STREAK)).is_true()
		assert_bool(_layer.shells.part_drawn(quad, ShellStreak.Part.CORE)).is_true()
	# No body is painted: the draw count is the missiles' only, and the page has no pill region.
	await await_idle_frame()
	assert_int(_layer.drawn_count()).is_equal(0)
	assert_bool(FxPage.shared().has_region(FxPage.effects_key(&"shell"))).is_false()
	var source: String = FileAccess.get_file_as_string(SCRIPT_PATH)
	for gone: String in ["SHELL_QUAD", "SHELL_REGION", "PAGE_SHELL", "_shell_on_page"]:
		assert_bool(source.contains(gone)).override_failure_message(gone).is_false()


func test_every_mapped_weapon_has_a_kind_whose_sixteen_frames_are_on_the_page() -> void:
	var projectile_weapons: Array[StringName] = []
	var dir: DirAccess = DirAccess.open("res://data/weapons")
	for file: String in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var weapon: WeaponDef = load("res://data/weapons/" + file) as WeaponDef
		var mapped: bool = DEFAULTS.proj_kind.has(weapon.id)
		if weapon.projectile_speed > 0:
			projectile_weapons.append(weapon.id)
			# Only a missile has a body; the shells are streaks (P886).
			assert_bool(mapped).override_failure_message(file).is_equal(KIND_OF.has(weapon.id))
		elif weapon.projectile_speed == 0:  # Hitscan: no slot, so no row.
			assert_bool(mapped).override_failure_message(file).is_false()
	var flying: Array[StringName] = KIND_OF.keys()
	flying.append_array(SHELL_WEAPONS)
	assert_array(projectile_weapons).contains_exactly_in_any_order(flying)
	assert_dict(DEFAULTS.proj_kind).is_equal(KIND_OF)
	var page: FxPage = FxPage.shared()
	# The page's kinds are the missiles' and the bomb's, which a bomber drops (P887, `BombFall`).
	var kinds: Array[StringName] = []
	kinds.assign(KIND_OF.values())
	kinds.append(&"bomb")
	assert_array(FxPage.PROJ_FACTION.keys()).contains_exactly_in_any_order(kinds)
	assert_array(DEFAULTS.proj_px.keys()).contains_exactly_in_any_order(kinds)
	for kind: StringName in FxPage.PROJ_FACTION:
		assert_bool(DEFAULTS.proj_px.has(kind)).override_failure_message(kind).is_true()
		for frame: int in HEADINGS:
			var note: String = "%s %d" % [kind, frame]
			(
				assert_bool(page.has_region(FxPage.proj_key(kind, frame)))
				. override_failure_message(note)
				. is_true()
			)
			assert_that(page.proj_region(kind, frame).size).is_not_equal(Vector2.ZERO)
	for kind: StringName in DEFAULTS.proj_kind.values():
		assert_bool(FxPage.PROJ_FACTION.has(kind)).override_failure_message(kind).is_true()


## A kind is drawn only when all 16 of its frames are on the page: one missing frame, not only frame
## 0, sends its weapon to the shell streak, never to an empty source rect.
func test_a_kind_missing_any_one_frame_is_drawn_as_a_shell_streak() -> void:
	_missiles()
	_set_slot(0, 7, Vector2i(1000, 1000), Vector2i(2000, 1000))
	_frame()
	assert_str(_layer.quad_kind(0)).is_equal(&"wildcatter_rocket")
	var kind: int = _layer._kind_names.find(&"wildcatter_rocket")
	var blanked: int = kind * FxPage.PROJ_FRAMES + 11
	var kept: Rect2 = _layer._frame_regions[blanked]
	_layer._frame_regions[blanked] = Rect2()
	_layer._read_anew()  # No match changes the page or a number.
	_frame()
	assert_str(_layer.quad_kind(0)).is_equal(&"shell")
	_layer._frame_regions[blanked] = kept
	_layer._read_anew()
	_frame()
	assert_str(_layer.quad_kind(0)).is_equal(&"wildcatter_rocket")


## A missile that did not move this tick has no heading: its frame is not turned at all.
func test_a_missile_with_no_move_is_not_turned() -> void:
	_missiles()
	_set_slot(0, 7, Vector2i(3000, 3000), Vector2i(3000, 3000))
	_frame()
	assert_int(_layer.active_count()).is_equal(1)
	assert_str(_layer.quad_kind(0)).is_equal(&"wildcatter_rocket")
	assert_float(_layer.quad_angle(0)).is_equal(0.0)


func test_the_quad_is_the_frame_of_the_page_drawn_at_the_width_of_its_kind_in_the_data() -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var names: Array[StringName] = [&"breaker_rocket", &"rocket", &"tank_cannon"]
	snap.weapon_ids = names
	_set_slot(0, 31, Vector2i(1000, 1000), Vector2i(2000, 1000), 1, 0)
	_set_slot(1, 32, Vector2i(1000, 3000), Vector2i(1000, 4000), 1, 1)
	_set_slot(2, 33, Vector2i(1000, 5000), Vector2i(1000, 6000), 1, 2)
	_frame()
	var page: FxPage = FxPage.shared()
	var kinds: Array[StringName] = [&"breaker_missile", &"wildcatter_rocket"]
	for quad: int in 2:
		var frame: int = _layer.quad_frame(quad)
		var region: Rect2 = _layer.quad_region(quad)
		assert_that(region).is_equal(page.region(FxPage.proj_key(kinds[quad], frame)))
		# The width is the data's, the height follows the frame's aspect.
		var width: float = DEFAULTS.proj_px[kinds[quad]]
		assert_vector(_layer.quad_size(quad)).is_equal_approx(
			Vector2(width, width * region.size.y / region.size.x), _eps()
		)
	# East is frame 6 and south frame 10; the breaker's canvas is 58x40 px of the 2x art.
	assert_int(_layer.quad_frame(0)).is_equal(6)
	assert_int(_layer.quad_frame(1)).is_equal(10)
	assert_vector(_layer.quad_size(0)).is_equal_approx(Vector2(29.0, 20.0), _eps())
	# The cannon's shell has no body, whatever the data says of kinds.
	assert_bool(_layer.quad_region(2).has_area()).is_false()
	assert_vector(_layer.quad_size(2)).is_equal(Vector2.ZERO)
	# Another width in the data is another size, for that kind only.
	var life: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	life.proj_px = life.proj_px.duplicate()
	var rocket_size: Vector2 = _layer.quad_size(1)
	life.proj_px[&"wildcatter_rocket"] = 40.0
	_layer.life = life
	_frame()
	assert_vector(_layer.quad_size(0)).is_equal_approx(Vector2(29.0, 20.0), _eps())
	assert_vector(_layer.quad_size(1)).is_equal_approx(rocket_size * 40.0 / rocket_size.x, _eps())
	# And another kind in the data is another body.
	life.proj_kind = life.proj_kind.duplicate()
	life.proj_kind[&"rocket"] = &"breaker_missile"
	_layer._read_anew()  # The same settings with another number: no match does that.
	_frame()
	assert_str(_layer.quad_kind(1)).is_equal(&"breaker_missile")


func test_the_frame_is_the_one_of_16_headings_that_the_move_points_to_at_every_boundary() -> void:
	_missiles()
	# Frame f faces the grid angle (f - 6) * 22.5 degrees (frame 6 faces +x); a move 11 degrees to
	# either side of it is still frame f, one 11.5 degrees on is the next. 4000 milli long, so the
	# integer rounding of the move is under a quarter of a degree.
	for frame: int in HEADINGS:
		var centre: float = float(frame - 6) * 22.5
		var cases: Array[Vector2] = [
			Vector2(centre, frame),
			Vector2(centre - 11.0, frame),
			Vector2(centre + 11.0, frame),
			Vector2(centre + 11.5, posmod(frame + 1, HEADINGS)),
			Vector2(centre - 11.5, posmod(frame - 1, HEADINGS)),
		]
		for at: int in cases.size():
			var from: Vector2i = Vector2i(10000, 10000)
			_set_slot(at, 40 + at, from, from + _move(cases[at].x))
		_frame()
		assert_int(_layer.active_count()).is_equal(cases.size())
		for at: int in cases.size():
			var note: String = "frame %d, %.1f degrees" % [frame, cases[at].x]
			assert_int(_layer.quad_frame(at)).override_failure_message(note).is_equal(
				int(cases[at].y)
			)


func test_the_turn_left_over_is_within_half_a_step_on_the_grid_and_none_on_a_frames_own_line(
) -> void:
	_missiles()
	var widest: float = 0.0
	var from: Vector2i = Vector2i(10000, 10000)
	for tenth: int in range(0, 3600, 7):  # Headings all round the circle, off the 22.5 steps.
		var degrees: float = float(tenth) / 10.0
		var move: Vector2i = _move(degrees)
		_set_slot(0, 70, from, from + move)
		_frame()
		var frame: int = _layer.quad_frame(0)
		var heading: float = deg_to_rad(float(frame - 6) * 22.5)
		var grid_off: float = rad_to_deg(
			angle_difference(atan2(float(move.y), float(move.x)), heading)
		)
		assert_float(absf(grid_off)).override_failure_message("%.1f" % degrees).is_less_equal(
			GRID_REMAINDER
		)
		# The turn is the screen angle of the move less the one the frame was baked at.
		var want: float = IsoProjection.screen_angle(float(move.x), float(move.y)) - _turn_of(frame)
		assert_float(_layer.quad_angle(0)).is_equal_approx(wrapf(want, -PI, PI), 0.0001)
		widest = maxf(widest, absf(rad_to_deg(_layer.quad_angle(0))))
	assert_float(widest).is_less_equal(SCREEN_REMAINDER)
	assert_float(widest).is_greater(5.0)  # The turn is really used.
	for frame: int in HEADINGS:  # A move along a frame's own heading is not turned.
		_set_slot(0, 71 + frame, from, from + _move(float(frame - 6) * 22.5))
		_frame()
		assert_int(_layer.quad_frame(0)).is_equal(frame)
		assert_float(absf(_layer.quad_angle(0))).is_less(deg_to_rad(0.6))


func test_the_effects_atlas_keeps_its_size_and_loses_the_rocket_and_the_shell_pill() -> void:
	assert_str(FxPage.EFFECTS_ART).is_equal(ATLAS_PATH)  # The page cuts the regions from it.
	assert_object(_layer._page.texture()).is_same(FxPage.shared().texture())
	var atlas: Texture2D = load(ATLAS_PATH)
	assert_vector(atlas.get_size()).is_equal(ATLAS_SIZE)
	var image: Image = atlas.get_image()
	for gone: Rect2i in [RETIRED, RETIRED_SHELL]:
		for y: int in range(gone.position.y, gone.end.y):
			for x: int in range(gone.position.x, gone.end.x):
				assert_float(image.get_pixel(x, y).a).is_equal(0.0)
	assert_bool(FxPage.shared().has_region(FxPage.effects_key(&"shell"))).is_false()
	assert_bool(FxPage.shared().has_region(FxPage.effects_key(&"rocket"))).is_false()


func test_the_draw_code_paints_nothing_but_page_quads_from_the_one_texture() -> void:
	# ADR 0011 section 3: one _draw(), page quads only. Pixels cannot be read headless, so the
	# script is: every draw call it makes is draw_texture_rect_region, after the draw_set_transform
	# that turns it (a body is turned by its remainder, which a plain rect cannot be), and there
	# is one _draw() and one texture, the effects page's.
	var source: String = ""
	for line: String in FileAccess.get_file_as_string(SCRIPT_PATH).split("\n"):
		source += line.get_slice("#", 0) + "\n"
	var calls: Array[String] = []
	var at: int = source.find("draw_")
	while at >= 0:
		var open: int = source.find("(", at)
		calls.append(source.substr(at, open - at))
		at = source.find("draw_", open)
	# The shadow's quad (P885b), then a missile's body (a shell has none, P886).
	(
		assert_array(calls)
		. is_equal(
			[
				"draw_set_transform",
				"draw_texture_rect_region",
				"draw_set_transform",
				"draw_texture_rect_region",
			]
		)
	)
	assert_int(source.count("func _draw()")).is_equal(1)
	# The page texture: in _draw, and twice in paint_exhaust (P883, P886: the exhaust and the shell
	# streaks go to EffectsLayer).
	assert_int(source.count("_page.texture()")).is_equal(3)
	assert_bool(source.contains("= load(")).is_false()  # No texture of its own: the page is it.
	assert_object(_layer._page.texture()).is_same(FxPage.shared().texture())
	# _draw is this loop and nothing else: one quad per planned quad, in the plan's order, centred
	# on its place and as big as its region.
	assert_array(_body_lines(source, "_draw")).is_equal(DRAW_BODY)


func test_draw_paints_every_planned_quad_and_none_once_the_last_slot_is_gone() -> void:
	_missiles()  # A shell has no body to paint (P886); a missile has.
	await await_idle_frame()  # The first draw of the new layer is behind us.
	assert_int(_layer.drawn_count()).is_equal(0)
	_set_slot(0, 41, Vector2i(1000, 1000), Vector2i(2000, 1000))
	_set_slot(1, 42, Vector2i(1000, 2000), Vector2i(2000, 2000))
	_frame()
	await await_idle_frame()
	assert_int(_layer.drawn_count()).is_equal(2)
	_runner.snapshot.proj_id[1] = 0  # One lands: the old plan must not stay.
	_frame()
	await await_idle_frame()
	assert_int(_layer.drawn_count()).is_equal(1)
	_runner.snapshot.proj_id[0] = 0  # The last one lands: a frame with no quad redraws too.
	_frame()
	assert_int(_layer.active_count()).is_equal(0)
	await await_idle_frame()
	assert_int(_layer.drawn_count()).is_equal(0)


func test_a_full_pool_of_live_shells_is_planned_and_drawn_slot_for_slot() -> void:
	# The edge of P42b: a full pool (data/rules.tres, 512 slots) is live at once, and the plan must
	# hold one quad, with its three floats, for every slot of it. The even slots fire the shell
	# weapon and the odd ones the rocket; slot s goes from (10 s, 4 s) milli 100 east and 50 north.
	var snap: MatchSnapshot = _runner.snapshot
	var by_name: Array[StringName] = [&"tank_cannon", &"rocket"]
	snap.weapon_ids = by_name
	var pool: int = snap.proj_id.size()
	assert_int(pool).is_equal(_runner.world.max_projectiles)
	for slot: int in pool:
		var from: Vector2i = Vector2i(10 * slot, 4 * slot)
		_set_slot(slot, 100 + slot, from, from + Vector2i(100, -50), 1, slot % 2)
	_frame()
	assert_int(_layer.active_count()).is_equal(pool)
	var full_turn: float = IsoProjection.screen_angle(100.0, -50.0)
	var turn: float = full_turn - _turn_of(5)  # A rocket is frame 5, turned by the rest.
	var page: FxPage = FxPage.shared()
	var wrong: Array[int] = []  # The quads that are not their slot's own, so that one assertion
	for index: int in pool:  # covers all 512 of them.
		var rocket: bool = index % 2 == 1
		var lift: float = ROCKET_LIFT if rocket else TANK_LIFT
		var expected: Vector2 = _px(Vector2(10 * index, 4 * index), lift)
		var region: Rect2 = page.proj_region(&"wildcatter_rocket", 5) if rocket else Rect2()
		if (
			_layer.quad_slot(index) != index
			or _layer.quad_position(index).distance_to(expected) > 0.01
			or _layer.quad_frame(index) != (5 if rocket else 0)
			or absf(_layer.quad_angle(index) - (turn if rocket else full_turn)) > 0.0001
			or _layer.quad_region(index) != region
		):
			wrong.append(index)
	assert_array(wrong).is_empty()
	var last: int = pool - 1
	assert_int(_layer.quad_slot(last)).is_equal(last)
	assert_vector(_layer.quad_position(last)).is_equal_approx(
		_px(Vector2(10 * last, 4 * last), ROCKET_LIFT), _eps()
	)
	assert_float(_layer.quad_angle(last)).is_equal_approx(turn, 0.0001)
	await await_idle_frame()
	assert_int(_layer.drawn_count()).is_equal(pool / 2)  # The rockets' bodies,
	assert_int(_layer.shells.count()).is_equal(pool / 2)  # and the shells' streaks.


func test_the_plan_grows_when_a_later_snapshot_has_more_slots_than_the_first() -> void:
	# The pool is fixed for a run, but a layer meets the snapshot of another run (other rules, so
	# another pool) and sizes its plan from the snapshot in front of it, not from the first it saw.
	var full: MatchSnapshot = _runner.snapshot
	_runner.snapshot = _small_snapshot(4, 3)
	_frame()
	assert_array(_slots()).is_equal([3])
	var live: Array[int] = [0, 1, 2, 3, 4, 100, 300, full.proj_id.size() - 1]
	_runner.snapshot = full  # 512 slots, of which these eight hold a shell.
	for slot: int in live:
		_set_slot(slot, 70 + slot, Vector2i(10 * slot, 0), Vector2i(10 * slot + 100, 0))
	_frame()
	assert_array(_slots()).is_equal(live)
	var last: int = live.size() - 1
	assert_vector(_layer.quad_position(last)).is_equal_approx(
		_px(Vector2(10 * live[last], 0)), _eps()
	)
	_runner.snapshot = _small_snapshot(4, 3)  # And back to a short table: it is not outgrown.
	_frame()
	assert_array(_slots()).is_equal([3])


func test_a_new_match_empties_the_layer_and_a_layer_without_a_snapshot_draws_nothing() -> void:
	_set_slot(0, 51, Vector2i(1000, 1000), Vector2i(2000, 1000))
	_frame()
	assert_int(_layer.active_count()).is_equal(1)
	var serial: int = _runner.snapshot.match_serial
	_runner.start()  # Another match: its slots are all free.
	assert_int(_runner.snapshot.match_serial).is_not_equal(serial)
	_frame()
	assert_int(_layer.active_count()).is_equal(0)
	_set_slot(0, 52, Vector2i(1000, 1000), Vector2i(2000, 1000))
	_frame()
	assert_int(_layer.active_count()).is_equal(1)
	_runner.snapshot = null  # A runner that has no snapshot: nothing, and no script error.
	_frame()
	assert_int(_layer.active_count()).is_equal(0)
	var bare: ProjectileLayer = auto_free(ProjectileLayer.new())
	add_child(bare)
	bare._process(0.0)  # And a layer with no runner at all.
	assert_int(bare.active_count()).is_equal(0)
	bare.runner = auto_free(MatchRunner.new())
	bare._process(0.0)
	assert_int(bare.active_count()).is_equal(0)


func test_frames_leave_no_new_objects_alive() -> void:
	_run_to(World.Event.SHOT)
	_runner.run_ticks(1)
	_frame()
	assert_int(_layer.active_count()).is_greater(0)
	var names: Array[StringName] = _runner.snapshot.weapon_ids.duplicate()
	names.append(&"rocket")  # A missile joins the cannon's shells: both paths of the plan run.
	_runner.snapshot.weapon_ids = names
	_set_slot(300, 900, Vector2i(1000, 1000), Vector2i(1300, 1100), 1, names.size() - 1)
	_frame()
	assert_str(_layer.quad_kind(_layer.active_count() - 1)).is_equal(&"wildcatter_rocket")
	await await_idle_frame()
	await await_idle_frame()  # The first idle frame leaves an object of the test runner behind.
	# Counts are read between the steps and asserted at the end: an assertion is an object too.
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for _frame_no: int in 20:
		_runner._process(0.002)  # Under one tick in all, so the snapshot stays.
		_layer._process(0.016)
	var after_frames: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_int(_layer.active_count()).is_greater(0)
	assert_float(after_frames).is_equal(before)


func test_the_main_scene_has_the_layer_after_the_bars_at_z_120_in_world_space_at_every_size(
) -> void:
	var main: Node2D = auto_free(load(MAIN_SCENE).instantiate())
	add_child(main)
	var names: Array[StringName] = []
	for child: Node in main.get_children():
		names.append(child.name)
	var at: int = names.find(&"ProjectileLayer")
	assert_int(at).is_greater(names.find(&"HealthBarLayer"))
	assert_int(at).is_less(names.find(&"MarkerLayer"))
	var layer: ProjectileLayer = main.get_node("ProjectileLayer")
	layer.reveal_enemies = true  # The middle of the map is in the dark at the start of the match.
	var runner: MatchRunner = main.get_node("MatchRunner")
	var camera: RtsCamera = main.get_node("Camera")
	assert_int(layer.z_index).is_equal(40)  # ADR 0023 section 2.
	assert_bool(layer.z_as_relative).is_false()
	assert_object(layer.runner).is_same(runner)
	# The sorted world gives the muzzle heights: the light tank's sheet, not the weapon's table row.
	assert_object(layer.world_sort).is_same(main.get_node("WorldSort"))
	var muzzle: float = float((load(IsoIndex.PATH) as IsoIndex).sheet(&"light_tank").muzzle_lift_px)
	assert_float(muzzle).is_greater(0.0)
	runner.paused = true  # The scene's runner plays on its own: hold it while the snapshot is set.
	for at_size: int in SIZES.size():
		get_window().size = SIZES[at_size]
		await await_idle_frame()
		assert_vector(camera.get_viewport_rect().size).is_equal(VIEWS[at_size])
		camera.zoom = Vector2.ONE
		camera.centre_on(IsoProjection.ground_to_px(24000, 24000))
		var snap: MatchSnapshot = runner.snapshot
		snap.proj_id[0] = 61
		snap.prev_proj_id[0] = 61
		snap.proj_x[0] = 24000  # The middle of the 48 x 48 map: px (0, 768).
		snap.proj_y[0] = 24000
		snap.prev_proj_x[0] = 24000
		snap.prev_proj_y[0] = 24000
		layer._process(0.0)
		assert_int(layer.active_count()).is_equal(1)
		# A world layer: the shell on the middle of the map is seen where the camera looks.
		# Lifted by the weapon's muzzle height, so it is seen that much above the middle.
		var seen: Vector2 = camera.world_to_screen(layer.to_global(layer.quad_position(0)))
		var lifted: Vector2 = VIEWS[at_size] * 0.5 - Vector2(0.0, muzzle)
		assert_vector(seen).is_equal_approx(lifted, Vector2(0.01, 0.01))


## A snapshot slot written for a view case: `slot` live with projectile id `id` of `owner_id`,
## going from `from` to `to` (milli-tiles), in the published snapshot and in the previous tick.
func _set_slot(
	slot: int, id: int, from: Vector2i, to: Vector2i, owner_id: int = 1, weapon: int = 0
) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = id
	snap.proj_owner[slot] = owner_id
	snap.proj_weapon[slot] = weapon
	snap.prev_proj_x[slot] = from.x
	snap.prev_proj_y[slot] = from.y
	snap.proj_x[slot] = to.x
	snap.proj_y[slot] = to.y


## A snapshot of a pool of `slots` projectile slots (the other columns are empty), with slot `live`
## holding a shell that has flown for two ticks, 1000 milli east.
func _small_snapshot(slots: int, live: int) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.proj_id.resize(slots)
	snap.prev_proj_id.resize(slots)
	snap.proj_owner.resize(slots)
	snap.proj_weapon.resize(slots)
	snap.proj_x.resize(slots)
	snap.proj_y.resize(slots)
	snap.prev_proj_x.resize(slots)
	snap.prev_proj_y.resize(slots)
	var weapons: Array[StringName] = [&"tank_cannon"]
	snap.weapon_ids = weapons
	snap.proj_id[live] = 9
	snap.prev_proj_id[live] = 9
	snap.proj_x[live] = 2000
	snap.prev_proj_x[live] = 1000
	return snap


func _frame() -> void:
	_layer._process(0.0)


## Makes weapon 0 of the snapshot a missile (the Wildcatters' `rocket`), so slots written with the
## default weapon show a baked body; the rocket's muzzle lift is `ROCKET_LIFT`.
func _missiles() -> void:
	var names: Array[StringName] = [&"rocket"]
	_runner.snapshot.weapon_ids = names


## The screen angle that frame `frame` was baked for: its grid heading, projected.
func _turn_of(frame: int) -> float:
	var grid: float = deg_to_rad(float(frame - 6) * 22.5)
	return IsoProjection.screen_angle(cos(grid), sin(grid))


## A move of 4000 milli along grid angle `degrees` (+x is 0, towards +y 90), in whole milli.
func _move(degrees: float) -> Vector2i:
	var radians: float = deg_to_rad(degrees)
	return Vector2i(roundi(4000.0 * cos(radians)), roundi(4000.0 * sin(radians)))


func _eps() -> Vector2:
	return Vector2(0.001, 0.001)


## The screen point (world px) of the ground point `milli`, as the layer projects it, `lift` px up.
func _px(milli: Vector2, lift: float = TANK_LIFT) -> Vector2:
	return IsoProjection.ground_to_px(roundi(milli.x), roundi(milli.y)) - Vector2(0.0, lift)


## The projectile slot of each quad in the plan, and its region.
func _slots() -> Array[int]:
	var slots: Array[int] = []
	for index: int in _layer.active_count():
		slots.append(_layer.quad_slot(index))
	return slots


## The slots that hold a shell in both the last snapshot and the one before (drawn), and those
## that hold one only in the last (new in the last tick).
func _old_slots() -> Array[int]:
	var snap: MatchSnapshot = _runner.snapshot
	var slots: Array[int] = []
	for slot: int in snap.proj_id.size():
		if snap.proj_id[slot] != 0 and snap.proj_id[slot] == snap.prev_proj_id[slot]:
			slots.append(slot)
	return slots


func _new_slots() -> Array[int]:
	var snap: MatchSnapshot = _runner.snapshot
	var slots: Array[int] = []
	for slot: int in snap.proj_id.size():
		if snap.proj_id[slot] != 0 and snap.proj_id[slot] != snap.prev_proj_id[slot]:
			slots.append(slot)
	return slots


## Plays ticks until the snapshot holds an event of `kind`; its tick, or 0 after 100 ticks.
func _run_to(kind: int) -> int:
	for _tick: int in 100:
		_runner.run_ticks(1)
		var events: PackedInt32Array = _runner.snapshot.events
		for at: int in range(0, events.size(), World.EVENT_STRIDE):
			if events[at] == kind:
				return _runner.snapshot.tick
	return 0


## Blue and red light tanks on tiles (10, 10) and (10, 13) of open grass: 3000 milli apart, inside
## the cannon's range of 4500, so they fire at each other from the first tick that picks a target.
func _duel() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	var spawns: Array[SpawnDef] = []
	for side: int in 2:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = side + 1
		spawn.unit = load("res://data/units/light_tank.tres")
		spawn.count = 1
		spawn.origin_tile = Vector2i(10, 10 + 3 * side)
		spawns.append(spawn)
	scenario.spawns = spawns
	return scenario


## The trimmed lines of the body of `func <name>(` in `source`, up to the next top-level line.
func _body_lines(source: String, name: String) -> Array[String]:
	var lines: Array[String] = []
	var inside: bool = false
	for line: String in source.split("\n"):
		if line.begins_with("func %s(" % name):
			inside = true
		elif inside and not line.is_empty() and not line.begins_with("\t"):
			break
		elif inside and not line.strip_edges().is_empty():
			lines.append(line.strip_edges())
	return lines
