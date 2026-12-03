extends GdUnitTestSuite
## The shells' hot streak (plan row P886, `docs/plans/2026-12-01-projectile-look.md` section 2 point
## 6), headless: `ProjectileLayer` plans, per drawn shell, a bright core on the shell's place and a
## streak behind it along its heading (`ShellStreak`, coded quads of the FX uber shader's JET mode,
## painted by `EffectsLayer`'s FxUber item, so no draw call moves). Pixels cannot be read headless,
## so the tests read the plan (`shells`, which `paint` draws one for one) and the twin's maths
## (`FxShade`); the readability test composites the quads over the grounds in a 32 px picture and
## reads the greyscale, as tests/art/test_artgen_readability.gd does for the frames.
## The fog case is test_fog_hiding.gd's, the allocation scan test_life_frames.gd's.

const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const GROUND_SHELLS: Array[StringName] = [
	&"tank_cannon",
	&"heavy_cannon",
	&"turret_gun",
	&"redoubt_gun",
	&"artillery_gun",
	&"arcline_gun",
]
const AA_SHELLS: Array[StringName] = [&"burst_stack_gun", &"sky_needle_gun"]
const ALL_SHELLS: Array[StringName] = [
	&"tank_cannon",
	&"heavy_cannon",
	&"turret_gun",
	&"redoubt_gun",
	&"artillery_gun",
	&"arcline_gun",
	&"burst_stack_gun",
	&"sky_needle_gun",
]
const HEADINGS: Array[float] = [0.0, 33.0, 90.0, 135.0, 202.5, 290.0, 351.0]
const FROM: Vector2i = Vector2i(10000, 10000)
## One tick of a 600 milli shell, the speed of the cannons (data/weapons/tank_cannon.tres).
const STEP: float = 600.0
## STYLE.md: the two grounds a combat effect must read on (grass_b #6F8F57 luminance 127, sand
## mid #CDB98F luminance 186).
const GRASS: Color = Color("6F8F57")
const SAND: Color = Color("CDB98F")
const PICTURE: int = 32
## Luminance (0 to 255) the core must stand off the ground by, and what share of the streak's
## length must stand off it by at least `STREAK_STEP`: measured in a scratch render at P886 (core
## 128 on grass, 69 on sand), then set under it with a margin.
const CORE_CONTRAST: float = 50.0
const STREAK_STEP: float = 18.0
const STREAK_SHARE: float = 0.5

var _runner: MatchRunner
var _layer: ProjectileLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _duel()
	_runner.start()
	_layer = auto_free(ProjectileLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The streak is the subject, not the fog (test_fog_hiding.gd).
	add_child(_layer)
	_layer.set_process(false)  # Frames come only from _frame().
	_runner.snapshot.weapon_ids = ALL_SHELLS.duplicate()


func after_test() -> void:
	CommandQueue.clear()


func test_every_shell_weapon_plans_a_streak_and_a_core_and_none_a_body() -> void:
	for weapon: int in ALL_SHELLS.size():
		_set_slot(weapon, 10 + weapon, FROM, FROM + Vector2i(600, 0), weapon)
	_frame()
	assert_int(_layer.active_count()).is_equal(ALL_SHELLS.size())
	assert_int(_layer.shells.count()).is_equal(ALL_SHELLS.size())
	for index: int in _layer.shells.count():
		var note: String = ALL_SHELLS[_layer.shells.weapon(index)]
		(
			assert_bool(_layer.shells.part_drawn(index, ShellStreak.Part.STREAK))
			. override_failure_message(note)
			. is_true()
		)
		(
			assert_bool(_layer.shells.part_drawn(index, ShellStreak.Part.CORE))
			. override_failure_message(note)
			. is_true()
		)
		assert_bool(_layer.quad_region(index).has_area()).override_failure_message(note).is_false()
		assert_str(_layer.quad_kind(index)).is_equal(&"shell")


func test_a_weapon_without_a_row_takes_the_default_class() -> void:
	var names: Array[StringName] = [&"mystery_gun", &"tank_cannon"]
	_runner.snapshot.weapon_ids = names
	_set_slot(0, 10, FROM, FROM + Vector2i(600, 0), 0)
	_set_slot(1, 11, FROM, FROM + Vector2i(600, 0), 1)
	_frame()
	assert_int(_layer.shells.count()).is_equal(2)
	for part: int in ShellStreak.PARTS:
		assert_that(_layer.shells.part_rect(0, part)).is_equal(_layer.shells.part_rect(1, part))
		var first: Color = _layer.shells.part_code(0, part)
		var second: Color = _layer.shells.part_code(1, part)  # Only the noise seed differs.
		assert_array([first.r8, first.g8, first.a8]).is_equal([second.r8, second.g8, second.a8])
	# The class is the data's `shell_default`, not a code table: another default, another look.
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.shell_default = &"aa"
	_layer.life = look
	_frame()
	assert_that(_layer.shells.part_rect(0, ShellStreak.Part.CORE).size).is_equal(
		Vector2(DEFAULTS.shell_core[&"aa"].x, DEFAULTS.shell_core[&"aa"].y)
	)
	assert_that(_layer.shells.part_rect(1, ShellStreak.Part.CORE).size).is_equal(
		Vector2(DEFAULTS.shell_core[&"ground"].x, DEFAULTS.shell_core[&"ground"].y)
	)


func test_the_data_maps_each_shell_weapon_to_a_class_with_a_row() -> void:
	for weapon_id: StringName in GROUND_SHELLS:
		assert_str(DEFAULTS.proj_shell.get(weapon_id, &"")).is_equal(&"ground")
	for weapon_id: StringName in AA_SHELLS:
		assert_str(DEFAULTS.proj_shell.get(weapon_id, &"")).is_equal(&"aa")
	assert_int(DEFAULTS.proj_shell.size()).is_equal(ALL_SHELLS.size())
	for shell_class: StringName in [&"ground", &"aa"]:
		assert_bool(DEFAULTS.shell_streak.has(shell_class)).is_true()
		assert_bool(DEFAULTS.shell_core.has(shell_class)).is_true()
		assert_bool(DEFAULTS.shell_age.has(shell_class)).is_true()
	# A missile is no shell: its body and exhaust are the missile's.
	assert_bool(DEFAULTS.proj_shell.has(&"rocket")).is_false()
	assert_bool(DEFAULTS.proj_shell.has(&"breaker_rocket")).is_false()


func test_the_aa_shell_is_thinner_and_brighter_than_the_ground_shell() -> void:
	_set_slot(0, 10, FROM, FROM + Vector2i(600, 0), 0)  # tank_cannon
	_set_slot(1, 11, FROM, FROM + Vector2i(600, 0), ALL_SHELLS.find(&"burst_stack_gun"))
	_set_slot(2, 12, FROM, FROM + Vector2i(600, 0), ALL_SHELLS.find(&"sky_needle_gun"))
	_frame()
	assert_int(_layer.shells.count()).is_equal(3)
	var streak: int = ShellStreak.Part.STREAK
	var core: int = ShellStreak.Part.CORE
	var glow: int = ShellStreak.Part.GLOW
	for aa: int in [1, 2]:
		assert_float(_layer.shells.part_rect(aa, glow).size.y).is_less(
			_layer.shells.part_rect(0, glow).size.y
		)
		assert_int(_layer.shells.part_code(aa, glow).a8).is_greater_equal(
			_layer.shells.part_code(0, glow).a8
		)
		# Thinner: the streak and the core are narrower.
		assert_float(_layer.shells.part_rect(aa, streak).size.y).is_less(
			_layer.shells.part_rect(0, streak).size.y
		)
		assert_float(_layer.shells.part_rect(aa, core).size.y).is_less(
			_layer.shells.part_rect(0, core).size.y
		)
		# Brighter: the streak's age (green byte of the code) is lower, hotter, and its alpha not
		# lower.
		assert_int(_layer.shells.part_code(aa, streak).g8).is_less(
			_layer.shells.part_code(0, streak).g8
		)
		assert_int(_layer.shells.part_code(aa, streak).a8).is_greater_equal(
			_layer.shells.part_code(0, streak).a8
		)
	# The same numbers as the data's, in the code bytes and the rect.
	var ground_age: int = roundi(DEFAULTS.shell_age[&"ground"] * 255.0)
	assert_int(_layer.shells.part_code(0, streak).g8).is_equal(ground_age)
	assert_float(_layer.shells.part_rect(0, streak).size.y).is_equal_approx(
		DEFAULTS.shell_streak[&"ground"].x, 0.0001
	)
	assert_float(_layer.shells.part_rect(1, core).size.y).is_equal_approx(
		DEFAULTS.shell_core[&"aa"].y, 0.0001
	)


func test_the_streak_lies_behind_the_core_along_the_heading() -> void:
	for degrees: float in HEADINGS:
		var move: Vector2i = _move(degrees)
		_set_slot(0, 10, FROM, FROM + move, 0)
		_frame()
		var heading: Vector2 = (
			(
				IsoProjection.ground_to_px(FROM.x + move.x, FROM.y + move.y)
				- IsoProjection.ground_to_px(FROM.x, FROM.y)
			)
			. normalized()
		)
		var back: Vector2 = Vector2.from_angle(_layer.shells.back_angle(0))
		var note: String = "heading %.1f" % degrees
		# The streak goes back from the shell: against the move, on its line.
		assert_float(back.dot(heading)).override_failure_message(note).is_less(-0.9999)
		var streak: Rect2 = _layer.shells.part_rect(0, ShellStreak.Part.STREAK)
		var core: Rect2 = _layer.shells.part_rect(0, ShellStreak.Part.CORE)
		assert_float(streak.position.x).is_equal(0.0)  # Its base on the shell's place.
		assert_float(streak.end.x).is_greater(core.end.x - 0.01)  # And it reaches past the core.
		assert_float(core.get_center().x).is_less(streak.get_center().x)  # The core is nearer the head.
		# The head is the quad's place, the shell itself.
		assert_vector(_layer.shells.head(0)).is_equal_approx(
			_layer.quad_position(0), Vector2(0.001, 0.001)
		)


func test_the_streak_is_as_long_as_the_distance_flown_in_the_data_frames_within_a_pixel() -> void:
	var share: float = float(DEFAULTS.shell_streak_ms) * Sim.TICK_RATE / 1000.0
	assert_int(DEFAULTS.shell_streak_ms).is_equal(50)  # Three frames at 60 fps.
	for degrees: float in HEADINGS:
		var move: Vector2i = _move(degrees)
		_set_slot(0, 10, FROM, FROM + move, 0)
		_frame()
		var flown: float = (
			(
				IsoProjection.ground_to_px(FROM.x + move.x, FROM.y + move.y)
				- IsoProjection.ground_to_px(FROM.x, FROM.y)
			)
			. length()
		)
		var want: float = clampf(
			flown * share, DEFAULTS.shell_streak[&"ground"].z, DEFAULTS.shell_streak[&"ground"].w
		)
		(
			assert_float(_layer.shells.length(0))
			. override_failure_message("heading %.1f" % degrees)
			. is_equal_approx(want, 1.0)
		)
		assert_float(_layer.shells.part_rect(0, ShellStreak.Part.STREAK).size.x).is_equal_approx(
			want, 1.0
		)
	# Another number of milliseconds in the data is another length; no code table holds it.
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.shell_streak_ms = 100
	_layer.life = look
	_set_slot(0, 10, FROM, FROM + Vector2i(300, 0), 0)
	_frame()
	var slow: float = IsoProjection.ground_to_px(10300, 10000).distance_to(
		IsoProjection.ground_to_px(10000, 10000)
	)
	assert_float(_layer.shells.length(0)).is_equal_approx(
		clampf(slow * 1.5, DEFAULTS.shell_streak[&"ground"].z, DEFAULTS.shell_streak[&"ground"].w),
		1.0
	)


func test_the_length_is_held_between_the_classs_shortest_and_longest() -> void:
	var streak: Vector4 = DEFAULTS.shell_streak[&"ground"]
	_set_slot(0, 10, FROM, FROM + Vector2i(10, 0), 0)  # A crawl.
	_set_slot(1, 11, FROM, FROM + Vector2i(6000, 0), 0)  # A leap.
	_frame()
	assert_float(_layer.shells.length(0)).is_equal_approx(streak.z, 0.0001)
	assert_float(_layer.shells.length(1)).is_equal_approx(streak.w, 0.0001)


func test_a_shell_that_did_not_move_has_no_heading_and_no_streak() -> void:
	_set_slot(0, 10, FROM, FROM, 0)
	_frame()
	assert_int(_layer.active_count()).is_equal(1)
	assert_int(_layer.shells.count()).is_equal(0)


func test_the_streak_follows_a_lobbed_shells_lifted_and_tilted_place() -> void:
	var lob: int = ALL_SHELLS.find(&"artillery_gun")
	var aim: Vector2i = FROM + Vector2i(0, 6000)
	_launch(0, 5, lob, FROM, aim, 12)
	_fly(0, 5, lob, FROM, aim, 12, 4)  # A third of the way up the lob.
	assert_int(_layer.shells.count()).is_equal(1)
	assert_float(_layer.quad_height(0)).is_greater(10.0)  # It is lifted,
	var flat_turn: float = IsoProjection.screen_angle(0.0, 1.0)
	assert_float(absf(_layer.quad_angle(0) - flat_turn)).is_greater(0.05)  # and tilted off it.
	# The head is the lifted place, not the ground path point.
	assert_vector(_layer.shells.head(0)).is_equal_approx(
		_layer.quad_position(0), Vector2(0.001, 0.001)
	)
	assert_float(_layer.shells.head(0).y).is_less(_layer.quad_shadow_position(0).y - 10.0)
	# The streak is turned by the same tilt as the body: its back angle is the flat way back
	# turned by the quad's remainder (shells have no frame, so the quad angle is the whole turn).
	var flat: float = Vector2.from_angle(_layer.quad_angle(0)).angle()
	var back: float = _layer.shells.back_angle(0)
	assert_float(absf(angle_difference(back, flat + PI))).is_less(0.0001)
	# And it is longer than the flat distance, by the climb.
	var flat_px: float = IsoProjection.ground_to_px(FROM.x, FROM.y + 1500).distance_to(
		IsoProjection.ground_to_px(FROM.x, FROM.y + 1000)
	)
	assert_float(_layer.shells.length(0)).is_greater(
		clampf(flat_px * 0.75, DEFAULTS.shell_streak[&"ground"].z, 100.0) - 0.01
	)


func test_reduced_effects_draw_a_plain_line_for_the_streak_and_one_for_the_core() -> void:
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.reduced = true
	_layer.life = look
	_set_slot(0, 10, FROM, FROM + Vector2i(600, 0), 0)
	_set_slot(1, 11, FROM, FROM + Vector2i(600, 600), ALL_SHELLS.find(&"sky_needle_gun"))
	await await_idle_frame()
	_layer._process(0.0)
	await await_idle_frame()
	assert_int(_layer.shells.count()).is_equal(2)
	assert_int(_layer.shells.drawn()).is_equal(4)  # Two plain lines for each shell.


func test_the_effects_layer_paints_three_coded_quads_for_each_shell_into_its_uber_item() -> void:
	var effects: EffectsLayer = auto_free(EffectsLayer.new())
	effects.runner = _runner
	effects.projectiles = _layer
	add_child(effects)
	effects.set_process(false)
	_set_slot(0, 10, FROM, FROM + Vector2i(600, 0), 0)
	_set_slot(1, 11, FROM, FROM + Vector2i(0, 600), ALL_SHELLS.find(&"sky_needle_gun"))
	_frame()
	effects._process(0.0)
	await await_idle_frame()
	assert_int(_layer.shells.count()).is_equal(2)
	assert_int(_layer.shells.drawn()).is_equal(6)  # A glow, a streak and a core each, one item.
	assert_int(_layer.drawn_count()).is_equal(0)  # No body: the layer's own item paints none.
	_runner.snapshot.proj_id[0] = 0
	_runner.snapshot.proj_id[1] = 0
	_frame()
	effects._process(0.0)
	await await_idle_frame()
	assert_int(_layer.shells.drawn()).is_equal(0)  # The item is cleared when the last one lands.


func test_a_shell_is_gone_with_its_slot_and_its_streak_with_it() -> void:
	_set_slot(0, 10, FROM, FROM + Vector2i(600, 0), 0)
	_frame()
	assert_int(_layer.shells.count()).is_equal(1)
	_runner.snapshot.proj_id[0] = 0
	_frame()
	assert_int(_layer.shells.count()).is_equal(0)


func test_the_streak_reads_on_grass_and_sand_in_greyscale_at_32_px() -> void:
	# A 32 px picture of the streak at zoom 1 (one px of the picture is one world px), the shell's
	# place at the middle, the two classes at three headings, composited over each ground the way
	# the additive blend does it (the twin's colour added to the ground). In luminance (0 to 255)
	# the core must stand off the ground by `CORE_CONTRAST`, and along the streak's own axis at
	# least `STREAK_SHARE` of its length must stand off it by `STREAK_STEP`.
	for ground: Color in [GRASS, SAND]:
		for weapon: StringName in [&"tank_cannon", &"sky_needle_gun"]:
			for degrees: float in [0.0, 90.0, 202.5]:
				var picture: Image = _picture(weapon, degrees, ground)
				var base: float = _luma(ground)
				var note: String = "%s %.1f on %s" % [weapon, degrees, ground.to_html(false)]
				var shells: ShellStreak = _layer.shells
				var middle: Vector2 = Vector2(PICTURE, PICTURE) * 0.5
				var back: Vector2 = Vector2.from_angle(shells.back_angle(0))
				var core: float = _core_contrast(picture, ground)
				assert_float(core).override_failure_message(note).is_greater(CORE_CONTRAST)
				var length: int = int(shells.length(0))
				var lit: int = 0
				for step: int in length:
					var along: Color = _pixel(picture, middle + back * (step + 0.5))
					lit += int(absf(_luma(along) - base) >= STREAK_STEP)
				assert_float(float(lit) / float(length)).override_failure_message(note).is_greater(
					STREAK_SHARE
				)


func test_the_core_reads_whatever_the_noise_seed_and_heading_are() -> void:
	# The shader's flame is bitten by value noise seeded by the projectile id, and a core a couple
	# of px wide can lose its whole body to a bad seed: at 3.6 x 2.4 px the ground class lost it for
	# 2 of 472 (id, heading) pairs and the AA class at 2.0 px wide for 27. The sizes of the data
	# hold on sand, the harder ground, for every one of 59 seeds at eight headings, both classes.
	for weapon: StringName in [&"tank_cannon", &"sky_needle_gun"]:
		var worst: float = 999.0
		for id: int in range(1, 60):
			for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
				var picture: Image = _picture(weapon, degrees, SAND, id)
				worst = minf(worst, _core_contrast(picture, SAND))
		assert_float(worst).override_failure_message(weapon).is_greater(CORE_CONTRAST)


func _frame() -> void:
	_layer._process(0.0)


func _set_slot(slot: int, id: int, from: Vector2i, to: Vector2i, weapon: int = 0) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = id
	snap.proj_owner[slot] = 1
	snap.proj_weapon[slot] = weapon
	snap.prev_proj_x[slot] = from.x
	snap.prev_proj_y[slot] = from.y
	snap.proj_x[slot] = to.x
	snap.proj_y[slot] = to.y


## A move of `STEP` milli along grid angle `degrees` (+x is 0, towards +y 90), in whole milli.
func _move(degrees: float) -> Vector2i:
	var radians: float = deg_to_rad(degrees)
	return Vector2i(roundi(STEP * cos(radians)), roundi(STEP * sin(radians)))


## `slot` holds a new projectile `id` of `weapon` launched at `from` for `aim`, `ticks` to fly.
func _launch(slot: int, id: int, weapon: int, from: Vector2i, aim: Vector2i, ticks: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = 0
	snap.proj_owner[slot] = 1
	snap.proj_weapon[slot] = weapon
	snap.proj_x[slot] = from.x
	snap.proj_y[slot] = from.y
	snap.prev_proj_x[slot] = from.x
	snap.prev_proj_y[slot] = from.y
	snap.proj_aim_x[slot] = aim.x
	snap.proj_aim_y[slot] = aim.y
	snap.proj_ticks[slot] = ticks
	_runner._micro_ticks = 0
	_layer._process(0.0)


## The tick that leaves the slot with `total - flown` ticks to fly: `flown / total` of the straight
## way from `from` to `aim`, a step behind in `prev`, at the start of the frame.
func _fly(
	slot: int, id: int, weapon: int, from: Vector2i, aim: Vector2i, total: int, flown: int
) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	var before: Vector2i = from + (aim - from) * (flown - 1) / total
	var after: Vector2i = from + (aim - from) * flown / total
	snap.proj_id[slot] = id
	snap.prev_proj_id[slot] = id
	snap.proj_weapon[slot] = weapon
	snap.prev_proj_x[slot] = before.x
	snap.prev_proj_y[slot] = before.y
	snap.proj_x[slot] = after.x
	snap.proj_y[slot] = after.y
	snap.proj_aim_x[slot] = aim.x
	snap.proj_aim_y[slot] = aim.y
	snap.proj_ticks[slot] = total - flown
	_runner._micro_ticks = 0
	_layer._process(0.0)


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


## The 32 px picture of one shell of `weapon` flying along grid angle `degrees` at zoom 1, its
## place at the middle, over `ground`: each pixel is the ground plus the twin's added colour of
## every quad the pixel falls in.
func _picture(weapon: StringName, degrees: float, ground: Color, id: int = 10) -> Image:
	var names: Array[StringName] = [weapon]
	_runner.snapshot.weapon_ids = names
	_set_slot(0, id, FROM, FROM + _move(degrees), 0)
	_frame()
	var shells: ShellStreak = _layer.shells
	assert_int(shells.count()).is_equal(1)
	var picture: Image = Image.create(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	picture.fill(ground)
	var middle: Vector2 = Vector2(PICTURE, PICTURE) * 0.5
	var at: Vector2 = shells.head(0)
	var turn: float = shells.back_angle(0)
	for y: int in PICTURE:
		for x: int in PICTURE:
			var seen: Color = ground
			for part: int in ShellStreak.PARTS:
				var local: Vector2 = (Vector2(x + 0.5, y + 0.5) - middle).rotated(-turn)
				var rect: Rect2 = shells.part_rect(0, part)
				if rect.has_point(local):
					var uv: Vector2 = (local - rect.position) / rect.size
					var added: Color = FxShade.shade(
						shells.part_code(0, part), Color.WHITE, uv, 0.0, DEFAULTS
					)
					seen = Color(
						minf(seen.r + added.r, 1.0),
						minf(seen.g + added.g, 1.0),
						minf(seen.b + added.b, 1.0)
					)
			picture.set_pixel(x, y, seen)
	assert_vector(at).is_not_equal(Vector2.INF)
	return picture


## How far the brightest of the 3 x 3 px round the shell's place (the middle) stands off `ground`.
func _core_contrast(picture: Image, ground: Color) -> float:
	var middle: Vector2 = Vector2(PICTURE, PICTURE) * 0.5
	var core: float = 0.0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var near: Color = _pixel(picture, middle + Vector2(dx, dy))
			core = maxf(core, absf(_luma(near) - _luma(ground)))
	return core


func _pixel(picture: Image, at: Vector2) -> Color:
	return picture.get_pixelv(Vector2i(at.floor()).clamp(Vector2i.ZERO, Vector2i(31, 31)))


func _luma(color: Color) -> float:
	return 255.0 * (0.299 * color.r + 0.587 * color.g + 0.114 * color.b)
