extends GdUnitTestSuite
## The hot exhaust of the missiles (plan row P883, `docs/plans/2026-12-01-projectile-look.md`
## section 2 point 3), headless: `ProjectileLayer` plans one exhaust per drawn missile quad, at the
## nozzle behind the body (`LifeSettings.proj_tail`, the P881 models) and along its heading; the
## quad's three coded parts are the shader's GLOW (halo) and JET (flame, core) with the page's UV
## cell, painted by `EffectsLayer`'s FxUber item, so the draw-call forecast does not move. Pixels
## cannot be read headless: the tests read the plan (`ProjectileExhaust` accessors, which `paint`
## draws one for one) and the twin's maths (`FxShade`); the shader against its twin is
## tests/render/render_fx_passthrough.gd, which this row does not extend (no new mode).
## The fog case is test_fog_hiding.gd's.

const DEFAULTS: LifeSettings = preload("res://data/life_settings.tres")
const MAIN_SCENE: String = "res://scenes/main.tscn"  # Read as text only.
## The missile weapons and their kind, typed again from the plan; the shells have none.
const MISSILES: Array[StringName] = [&"breaker_rocket", &"rocket"]
const KIND_OF: Dictionary[StringName, StringName] = {
	&"breaker_rocket": &"breaker_missile",
	&"rocket": &"wildcatter_rocket",
}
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
## Headings of the move on the grid, in degrees: frame headings and off them.
const HEADINGS: Array[float] = [0.0, 33.0, 90.0, 135.0, 202.5, 290.0, 351.0]
const FROM: Vector2i = Vector2i(10000, 10000)

var _runner: MatchRunner
var _layer: ProjectileLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = _duel()
	_runner.start()
	_layer = auto_free(ProjectileLayer.new())
	_layer.runner = _runner
	_layer.reveal_enemies = true  # The exhaust is the subject, not the fog (test_fog_hiding.gd).
	add_child(_layer)
	_layer.set_process(false)  # Frames come only from _frame().
	var names: Array[StringName] = MISSILES.duplicate()
	_runner.snapshot.weapon_ids = names


func after_test() -> void:
	CommandQueue.clear()


func test_the_nozzle_is_the_tail_of_the_body_along_its_move_at_every_heading() -> void:
	for weapon: int in MISSILES.size():
		var kind: StringName = KIND_OF[MISSILES[weapon]]
		var tail: float = DEFAULTS.proj_tail[kind]
		for degrees: float in HEADINGS:
			var move: Vector2i = _move(degrees)
			_set_slot(0, 10, FROM, FROM + move, weapon)
			_frame()
			var note: String = "%s at %.1f" % [kind, degrees]
			assert_int(_layer.exhaust_count()).override_failure_message(note).is_equal(1)
			# The body's centre is its quad (alpha 0: the previous position); the nozzle is the
			# ground point `tail` tiles behind it along the move, projected and lifted alike.
			var unit: Vector2 = Vector2(move) / Vector2(move).length()
			var behind: Vector2 = Vector2(FROM) - unit * tail * 1000.0
			var lift: Vector2 = _layer.quad_position(0) - IsoProjection.ground_to_px(FROM.x, FROM.y)
			var want: Vector2 = (
				IsoProjection.ground_to_px(roundi(behind.x), roundi(behind.y)) + lift
			)
			var screen: float = IsoProjection.screen_angle(float(move.x), float(move.y))
			want += Vector2.from_angle(screen + PI) * DEFAULTS.proj_rim[kind]  # The rim past it.
			var got: Vector2 = _layer.exhaust().nozzle(0)
			assert_float(got.distance_to(want)).override_failure_message(note).is_less(0.1)
			# Pointing away from the body along the screen angle of the move.
			(
				assert_float(absf(angle_difference(_layer.exhaust().back_angle(0), screen + PI)))
				. is_less(0.001)
			)


func test_the_nozzle_is_on_the_baked_bodys_tail_within_a_pixel() -> void:
	# Against the art itself: a frame's own heading is turned by nothing, so the nozzle must lie on
	# the far end of the opaque pixels of the page frame along its axis, centred on the quad.
	_assert_nozzles_on_the_tail(1.0)


## Lens 2: the body drawn at another `proj_px` (here 1.5 times and 0.75 times its natural width)
## keeps its exhaust on its tail, because the nozzle's offset scales with the drawn width. The
## fit's small error at the natural width (under 1 px) scales with it: the bound is 1 px x factor.
func test_the_nozzle_follows_the_tail_when_proj_px_changes() -> void:
	for factor: float in [1.5, 0.75]:
		var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
		var widths: Dictionary[StringName, float] = {}
		for kind: StringName in DEFAULTS.proj_px:
			widths[kind] = DEFAULTS.proj_px[kind] * factor
		look.proj_px = widths
		_layer.life = look
		_assert_nozzles_on_the_tail(maxf(1.0, factor))


func test_each_exhaust_is_a_halo_of_glow_and_a_flame_and_core_of_jet_from_the_data() -> void:
	for weapon: int in MISSILES.size():
		var kind: StringName = KIND_OF[MISSILES[weapon]]
		_set_slot(0, 10, FROM, FROM + _move(33.0), weapon)
		_frame()
		var exhaust: ProjectileExhaust = _layer.exhaust()
		var nozzle: Vector2 = exhaust.nozzle(0)
		var back: float = exhaust.back_angle(0)
		for part: int in ProjectileExhaust.PARTS:
			assert_bool(exhaust.part_drawn(0, part)).is_true()
		var halo: Vector3 = DEFAULTS.proj_halo[kind]
		var flame: Vector3 = DEFAULTS.proj_flame[kind]
		var core: Vector3 = DEFAULTS.proj_core[kind]
		# The halo: glow, round, centred `halo.z` behind the nozzle.
		var code: Color = exhaust.part_code(0, ProjectileExhaust.Part.HALO)
		assert_int(FxShade.mode_of(code)).is_equal(FxShade.Mode.GLOW)
		assert_int(code.a8).is_equal(roundi(halo.y * 255.0))
		assert_vector(exhaust.part_origin(0, ProjectileExhaust.Part.HALO)).is_equal_approx(
			nozzle + Vector2.from_angle(back) * halo.z, Vector2(0.001, 0.001)
		)
		assert_float(exhaust.part_angle(0, ProjectileExhaust.Part.HALO)).is_equal(0.0)
		assert_vector(exhaust.part_rect(0, ProjectileExhaust.Part.HALO).size).is_equal(
			Vector2(halo.x, halo.x)
		)
		assert_vector(exhaust.part_rect(0, ProjectileExhaust.Part.HALO).get_center()).is_equal(
			Vector2.ZERO
		)
		# The flame and the core: jets with their base on the nozzle, lying back along the heading,
		# the core hotter (age 0) than the flame (cooled).
		var shapes: Array[Vector3] = [flame, core]
		for at: int in 2:
			var part: int = ProjectileExhaust.Part.FLAME + at
			var jet: Color = exhaust.part_code(0, part)
			assert_int(FxShade.mode_of(jet)).is_equal(FxShade.Mode.JET)
			assert_int(jet.a8).is_equal(roundi(shapes[at].z * 255.0))
			assert_vector(exhaust.part_origin(0, part)).is_equal(nozzle)
			assert_float(exhaust.part_angle(0, part)).is_equal(back)
			var rect: Rect2 = exhaust.part_rect(0, part)
			assert_vector(rect.position).is_equal(Vector2(0.0, -0.5 * shapes[at].y))
			assert_vector(rect.size).is_equal(Vector2(shapes[at].x, shapes[at].y))
		var flame_code: Color = exhaust.part_code(0, ProjectileExhaust.Part.FLAME)
		var core_code: Color = exhaust.part_code(0, ProjectileExhaust.Part.CORE)
		assert_int(core_code.g8).is_equal(0)
		assert_int(flame_code.g8).is_greater(core_code.g8)
		# The core is shorter and fatter than the flame, the halo wider than both.
		assert_float(core.x).is_less(flame.x)
		assert_float(halo.x).is_greater(flame.y)


func test_the_flame_flickers_on_match_time_only() -> void:
	_set_slot(0, 10, FROM, FROM + _move(33.0), 0)
	_frame()
	var exhaust: ProjectileExhaust = _layer.exhaust()
	var code: Color = exhaust.part_code(0, ProjectileExhaust.Part.FLAME)
	# The plan is the same frame after frame, so what moves the flame is the shader's now_ms.
	for frame: int in 5:
		_frame()
		assert_that(exhaust.part_code(0, ProjectileExhaust.Part.FLAME)).is_equal(code)
	# The flame over its whole quad (the jet's local UV), summed: it moves with match time.
	var seen: Dictionary[float, bool] = {}
	for ms: int in range(0, 1200, 67):
		var total: float = _flame_sum(code, float(ms))
		assert_float(_flame_sum(code, float(ms))).is_equal(total)  # Pure in now_ms.
		seen[total] = true
	assert_int(seen.size()).is_greater(10)  # It does change from one tick of time to the next.
	# And the item's now_ms is match time: it is what FxUber.follow sets, never TIME.
	var item: FxUber = FxUber.attach(auto_free(Node2D.new()))
	item.follow(1234.0, false)
	assert_float(item.material.get_shader_parameter(&"now_ms")).is_equal(1234.0)


## The exhaust is painted in EffectsLayer's uber item: its flame ramp and flicker are the data's
## (life_settings), as AirFx's, not the shader's defaults.
func test_the_effects_item_the_exhaust_is_painted_in_takes_the_datas_look() -> void:
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.flame_flicker = 0.7
	look.glow_color = Color(0.2, 0.4, 0.6)
	var effects: EffectsLayer = auto_free(EffectsLayer.new())
	effects.runner = _runner
	effects.life = look
	add_child(effects)
	effects.set_process(false)
	effects._process(0.0)
	var item: FxUber = effects.get_node("FxUber") as FxUber
	var made: ShaderMaterial = item.material as ShaderMaterial
	assert_float(made.get_shader_parameter(&"flicker")).is_equal(0.7)
	assert_that(made.get_shader_parameter(&"glow_color")).is_equal(Vector3(0.2, 0.4, 0.6))


func test_a_shell_has_no_exhaust_and_a_missile_beside_it_has_one() -> void:
	var names: Array[StringName] = SHELL_WEAPONS.duplicate()
	names.append(&"rocket")
	_runner.snapshot.weapon_ids = names
	for index: int in names.size():
		_set_slot(
			index,
			20 + index,
			Vector2i(1000, 1000 * (index + 1)),
			Vector2i(1900, 1000 * (index + 1)),
			index
		)
	_frame()
	assert_int(_layer.active_count()).is_equal(names.size())
	assert_int(_layer.exhaust_count()).is_equal(1)
	var shells: Array[StringName] = SHELL_WEAPONS.duplicate()
	_runner.snapshot.weapon_ids = shells  # Only shells: none, as a snapshot with no weapon table.
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(0)
	var none: Array[StringName] = []
	_runner.snapshot.weapon_ids = none
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(0)


func test_a_new_slot_and_a_still_missile_have_no_exhaust_until_they_have_a_heading() -> void:
	_set_slot(0, 31, FROM, FROM + _move(0.0), 0)
	_runner.snapshot.prev_proj_id[0] = 0  # New in the last tick: the body is not drawn either.
	_set_slot(1, 32, FROM, FROM, 0)  # Did not move: no heading.
	_runner.snapshot.prev_proj_id[0] = 0
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(0)
	_set_slot(2, 33, FROM, FROM + _move(90.0), 0)
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(1)


func test_there_is_one_exhaust_per_drawn_missile_in_the_planned_order() -> void:
	for index: int in 6:
		_set_slot(index * 3, 40 + index, FROM, FROM + _move(60.0 * index), index % 2)
	_frame()
	assert_int(_layer.active_count()).is_equal(6)
	assert_int(_layer.exhaust_count()).is_equal(6)
	for index: int in 6:
		var kind: StringName = KIND_OF[MISSILES[index % 2]]
		assert_str(_layer.quad_kind(index)).is_equal(kind)
		assert_int(_layer.exhaust().kind(index)).is_equal(FxPage.PROJ_FACTION.keys().find(kind))
	_runner.snapshot.proj_id[3] = 0  # One lands: its exhaust goes with it.
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(5)


func test_reduced_effects_plan_no_exhaust_and_the_body_is_drawn_as_before() -> void:
	_set_slot(0, 10, FROM, FROM + _move(33.0), 0)
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(1)
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.reduced = true
	_layer.life = look
	_frame()
	assert_int(_layer.active_count()).is_equal(1)
	assert_int(_layer.exhaust_count()).is_equal(0)
	look.reduced = false
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(1)


func test_the_data_has_a_complete_row_for_each_missile_kind() -> void:
	var kinds: Array[StringName] = KIND_OF.values()
	for table: Dictionary in [
		DEFAULTS.proj_tail,
		DEFAULTS.proj_rim,
		DEFAULTS.proj_flame,
		DEFAULTS.proj_core,
		DEFAULTS.proj_halo
	]:
		assert_array(table.keys()).contains_exactly_in_any_order(kinds)
	var fresh: LifeSettings = LifeSettings.new()  # The script defaults are the file's numbers.
	assert_dict(fresh.proj_tail).is_equal(DEFAULTS.proj_tail)
	assert_dict(fresh.proj_rim).is_equal(DEFAULTS.proj_rim)
	assert_dict(fresh.proj_flame).is_equal(DEFAULTS.proj_flame)
	assert_dict(fresh.proj_core).is_equal(DEFAULTS.proj_core)
	assert_dict(fresh.proj_halo).is_equal(DEFAULTS.proj_halo)
	for kind: StringName in kinds:  # The nozzle is inside the body's length (the model's tail).
		assert_float(DEFAULTS.proj_tail[kind]).is_between(0.2, 0.3)
		assert_float(DEFAULTS.proj_halo[kind].y).is_between(0.1, 1.0)
		assert_float(DEFAULTS.proj_flame[kind].z).is_between(0.1, 1.0)


func test_a_kind_without_a_tail_row_has_no_exhaust() -> void:
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.proj_tail = {}
	_layer.life = look
	_set_slot(0, 10, FROM, FROM + _move(33.0), 0)
	_frame()
	assert_int(_layer.active_count()).is_equal(1)
	assert_int(_layer.exhaust_count()).is_equal(0)


func test_a_hidden_layer_has_no_exhaust_to_paint() -> void:
	_set_slot(0, 10, FROM, FROM + _move(33.0), 0)
	_frame()
	assert_int(_layer.exhaust_count()).is_equal(1)
	_layer.visible = false
	assert_int(_layer.exhaust_count()).is_equal(0)
	_layer.visible = true
	assert_int(_layer.exhaust_count()).is_equal(1)


func test_the_exhaust_is_painted_in_the_effects_layers_uber_item_and_costs_no_item() -> void:
	var effects: EffectsLayer = auto_free(EffectsLayer.new())
	effects.runner = _runner
	effects.projectiles = _layer
	add_child(effects)
	effects.set_process(false)
	(
		assert_int(_layer.get_children().filter(func(n: Node) -> bool: return n is FxUber).size())
		. is_equal(0)
	)
	var items: Array[Node] = effects.get_children().filter(
		func(n: Node) -> bool: return n is FxUber
	)
	assert_int(items.size()).is_equal(1)
	_set_slot(0, 10, FROM, FROM + _move(33.0), 0)
	_set_slot(1, 11, FROM + Vector2i(0, 3000), FROM + Vector2i(0, 3000) + _move(200.0), 1)
	_frame()
	effects._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_exhaust()).is_equal(2 * ProjectileExhaust.PARTS)
	# The last missile lands: the frame after clears what was painted.
	_runner.snapshot.proj_id[0] = 0
	_runner.snapshot.proj_id[1] = 0
	_frame()
	effects._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_exhaust()).is_equal(0)
	# Reduced effects: no material and no sprite, so nothing is painted.
	var look: LifeSettings = DEFAULTS.duplicate() as LifeSettings
	look.reduced = true
	effects.life = look
	_set_slot(0, 12, FROM, FROM + _move(33.0), 0)
	_frame()
	effects._process(0.0)
	await await_idle_frame()
	assert_int(_layer.drawn_exhaust()).is_equal(0)


func test_the_effects_item_the_exhaust_is_painted_in_runs_on_match_time() -> void:
	# The flame's flicker is the shader's `now_ms`, which EffectsLayer sets from LifeClock (match
	# time, never TIME): it is the clock of the snapshot and moves only as the match does.
	var effects: EffectsLayer = auto_free(EffectsLayer.new())
	effects.runner = _runner
	effects.projectiles = _layer
	add_child(effects)
	effects.set_process(false)
	var item: FxUber = (
		effects.get_children().filter(func(n: Node) -> bool: return n is FxUber)[0] as FxUber
	)
	effects._process(0.0)
	var first: float = item.material.get_shader_parameter(&"now_ms")
	assert_float(first).is_equal(LifeClock.ms(_runner.snapshot, _runner.alpha()))
	effects._process(0.0)  # Another frame at the same match time: the same flicker.
	assert_float(item.material.get_shader_parameter(&"now_ms")).is_equal(first)
	_runner.run_ticks(3)
	effects._process(0.0)
	var later: float = item.material.get_shader_parameter(&"now_ms")
	assert_float(later).is_equal(LifeClock.ms(_runner.snapshot, _runner.alpha()))
	assert_float(later).is_greater(first)


func test_the_scenes_wire_the_exhaust_and_the_layer_comes_before_the_effects_layer() -> void:
	# Read as text (the main scene needs the menu rig): the effects layer is told which layer's
	# exhaust it paints, and that layer is earlier in the tree, so its plan is the frame's.
	for path: String in [MAIN_SCENE, "res://scenes/dev/perf_arena.tscn"]:
		var text: String = FileAccess.get_file_as_string(path)
		var effects: int = text.find('[node name="EffectsLayer"')
		var shells: int = text.find('[node name="ProjectileLayer"')
		assert_int(shells).override_failure_message(path).is_greater(-1)
		assert_int(effects).override_failure_message(path).is_greater(shells)
		var block: String = text.substr(effects, text.find("\n[node", effects) - effects)
		assert_bool(block.contains('projectiles = NodePath("../ProjectileLayer")')).is_true()
		assert_bool(block.contains('"projectiles", "unit_layer")]')).is_true()
	assert_bool(_layer.get_children().is_empty()).is_true()  # No item of its own.


func _flame_sum(code: Color, ms: float) -> float:
	var total: float = 0.0
	for gy: int in 12:
		for gx: int in 12:
			var luv: Vector2 = Vector2((gx + 0.5) / 12.0, (gy + 0.5) / 12.0)
			total += FxShade.flame(code, Vector2(luv.y, 1.0 - luv.x), ms, DEFAULTS).x
	return total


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


func _frame() -> void:
	_layer._process(0.0)


## The screen angle that frame `frame` was baked for: its grid heading, projected.
func _turn_of(frame: int) -> float:
	var grid: float = deg_to_rad(float(frame - 6) * 22.5)
	return IsoProjection.screen_angle(cos(grid), sin(grid))


## A move of 4000 milli along grid angle `degrees` (+x is 0, towards +y 90), in whole milli.
func _move(degrees: float) -> Vector2i:
	var radians: float = deg_to_rad(degrees)
	return Vector2i(roundi(4000.0 * cos(radians)), roundi(4000.0 * sin(radians)))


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


## For each missile and five headings on a frame's own line: the nozzle is within 1 px of the far
## end of the opaque pixels of its page frame (within `bound` px), as drawn at the layer's current
## `proj_px`.
func _assert_nozzles_on_the_tail(bound: float) -> void:
	var page: FxPage = FxPage.shared()
	var image: Image = page.texture().get_image()
	for weapon: int in MISSILES.size():
		var kind: StringName = KIND_OF[MISSILES[weapon]]
		for frame: int in [6, 10, 0, 2, 13]:
			var grid: float = float(frame - 6) * 22.5
			_set_slot(0, 10, FROM, FROM + _move(grid), weapon)
			_frame()
			assert_int(_layer.quad_frame(0)).is_equal(frame)
			var region: Rect2i = Rect2i(page.proj_region(kind, frame))
			var scale: float = _layer.quad_size(0).x / float(region.size.x)
			var axis: Vector2 = Vector2.from_angle(_turn_of(frame))
			var reach: float = 0.0  # The farthest opaque pixel behind the centre, world px.
			var middle: Vector2 = Vector2(region.size) * 0.5
			for y: int in region.size.y:
				for x: int in region.size.x:
					if image.get_pixel(region.position.x + x, region.position.y + y).a > 0.5:
						var along: float = (Vector2(x + 0.5, y + 0.5) - middle).dot(axis) * scale
						reach = minf(reach, along)
			var nozzle: float = (_layer.exhaust().nozzle(0) - _layer.quad_position(0)).length()
			(
				assert_float(absf(-reach - nozzle))
				. override_failure_message(
					"%s frame %d: body tail %.2f, nozzle %.2f" % [kind, frame, -reach, nozzle]
				)
				. is_less(bound)
			)
