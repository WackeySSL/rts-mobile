extends GdUnitTestSuite
## Projectiles, combat effects and craters on relief (ADR 0055 section 9, plan P687b). A shell is
## lifted by the ground lift under it, glided so that it never moves more than the frame's travel;
## a flash, a tracer, a puff and a burst stand on the lift of their own points; a crater on a
## plateau lies in the sorted world on the top. A map without relief draws exactly as before.
## The relief is support/lifted_relief.gd's; the layers are compared with twins that have none, so
## the muzzle heights (`SpriteLift`) cancel out and only the lift is left.

const Effects: GDScript = preload("res://tests/view/support/effects_rig.gd")
const Relief32: GDScript = preload("res://tests/view/support/lifted_relief.gd")
const LIFT: float = float(Relief.LIFT_PX)
const STEP_MILLI: int = 100  ## How far a test shell moves between two frames.

var _runner: MatchRunner
var _sort: WorldSort  ## With the relief.
var _flat_sort: WorldSort  ## Without: what a map with no relief has.
var _shells: ProjectileLayer
var _flat_shells: ProjectileLayer
var _effects: EffectsLayer
var _flat_effects: EffectsLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Effects.duel()
	_runner.start()
	_sort = auto_free(WorldSort.new())
	_sort.set_relief(Relief32.field())
	_flat_sort = auto_free(WorldSort.new())
	add_child(_sort)
	add_child(_flat_sort)
	_shells = _shell_layer(_sort)
	_flat_shells = _shell_layer(_flat_sort)
	_effects = _effects_layer(_sort)
	_flat_effects = _effects_layer(_flat_sort)


func after_test() -> void:
	CommandQueue.clear()


func _shell_layer(sort: WorldSort) -> ProjectileLayer:
	var layer: ProjectileLayer = auto_free(ProjectileLayer.new())
	layer.runner = _runner
	layer.world_sort = sort
	layer.reveal_enemies = true
	add_child(layer)
	layer.set_process(false)
	return layer


func _effects_layer(sort: WorldSort) -> EffectsLayer:
	var layer: EffectsLayer = auto_free(EffectsLayer.new())
	layer.runner = _runner
	layer.world_sort = sort
	layer.reveal_enemies = true
	layer.clock = func() -> int: return 0
	add_child(layer)
	layer.set_process(false)
	return layer


## Puts a shell (id 7, slot 0) at `at`, standing (its two positions alike), and plans a frame of
## both shell layers. Returns the lift the lifted one is drawn at, px.
func _shell_at(at: Vector2i, id: int = 7) -> float:
	var snap: MatchSnapshot = _runner.snapshot
	snap.proj_id[0] = id
	snap.prev_proj_id[0] = id
	snap.proj_weapon[0] = _weapon(&"tank_cannon")
	snap.prev_proj_x[0] = at.x
	snap.prev_proj_y[0] = at.y
	snap.proj_x[0] = at.x
	snap.proj_y[0] = at.y
	_shells._process(0.0)
	_flat_shells._process(0.0)
	assert_int(_shells.active_count()).is_equal(1)
	return _flat_shells.quad_position(0).y - _shells.quad_position(0).y


func test_a_shell_is_lifted_by_the_ground_under_it() -> void:
	assert_float(_shell_at(Vector2i(5000, 3500))).is_equal(LIFT)  # Plateau A.
	assert_float(_shell_at(Vector2i(5000, 12500), 8)).is_equal(0.0)  # Low ground.
	assert_float(_shell_at(Vector2i(9500, 8000), 9)).is_equal(16.0)  # Half way up the ramp.
	assert_float(_shells.quad_position(0).x).is_equal(_flat_shells.quad_position(0).x)


func test_a_shell_down_the_ramp_follows_it_with_no_jump() -> void:
	var field: ReliefField = _sort.relief
	var travel: float = IsoProjection.ground_to_px(0, STEP_MILLI).length()  # Px per frame.
	var last: float = _shell_at(Vector2i(9500, 6000))
	for y: int in range(6000 + STEP_MILLI, 10001, STEP_MILLI):
		var lift: float = _shell_at(Vector2i(9500, y))
		var note: String = "y %d" % y
		assert_float(lift).override_failure_message(note).is_equal(float(field.lift_at(9500, y)))
		assert_float(absf(lift - last)).override_failure_message(note).is_less_equal(travel)
		last = lift
	assert_float(last).is_equal(0.0)


func test_a_shell_off_a_cliff_glides_down_by_at_most_its_travel() -> void:
	var last: float = _shell_at(Vector2i(16500, 3500))
	assert_float(last).is_equal(LIFT)
	var gliding: bool = false
	var travel: float = IsoProjection.ground_to_px(STEP_MILLI, 0).length()
	for x: int in range(16500 + STEP_MILLI, 22001, STEP_MILLI):
		var lift: float = _shell_at(Vector2i(x, 3500))
		assert_float(absf(lift - last)).is_less_equal(travel + 0.0001)
		gliding = gliding or (x >= 18000 and lift > 0.0)
		last = lift
	assert_bool(gliding).is_true()  # The ground under it is 0 from x 18000, the shell is not yet.
	assert_float(last).is_equal(0.0)


func test_a_new_shell_in_a_used_slot_starts_at_its_own_ground_lift() -> void:
	_shell_at(Vector2i(5000, 3500))
	assert_float(_shell_at(Vector2i(5000, 12500), 99)).is_equal(0.0)  # Another id: no glide.


func test_lifted_shell_frames_make_no_object() -> void:
	_shell_at(Vector2i(16500, 3500))
	await await_idle_frame()
	await await_idle_frame()
	var snap: MatchSnapshot = _runner.snapshot
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for step: int in 40:
		snap.prev_proj_x[0] = 16500 + step * STEP_MILLI
		snap.proj_x[0] = 16500 + step * STEP_MILLI
		_shells._process(0.0)
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_float(after).is_equal(before)


func test_without_relief_the_shells_are_drawn_exactly_as_with_no_sorted_world() -> void:
	var bare: ProjectileLayer = _shell_layer(null)
	_shell_at(Vector2i(5000, 3500))
	_runner._process(1.0 / 60.0)
	_flat_shells._process(0.0)
	bare._process(0.0)
	assert_vector(_flat_shells.quad_position(0)).is_equal(bare.quad_position(0))
	assert_float(_flat_shells.quad_angle(0)).is_equal(bare.quad_angle(0))


## Delivers `events` as one tick's to both effect layers and plans a frame of each.
func _tick_with(events: PackedInt32Array) -> void:
	for layer: EffectsLayer in [_effects, _flat_effects]:
		layer._empty()
	_runner.snapshot.events = events
	_runner.ticked.emit(_runner.snapshot.tick)
	_effects._process(0.0)
	_flat_effects._process(0.0)


func _weapon(id: StringName) -> int:
	return _runner.snapshot.weapon_ids.find(id)


func test_an_impact_on_the_plateau_puffs_on_its_top() -> void:
	_tick_with(Effects.impact(Vector2i(5000, 3500), _weapon(&"rocket")))
	assert_int(_effects.quad_count()).is_equal(1)
	var lifted: Rect2 = _effects.quad_rect(0)
	var flat: Rect2 = _flat_effects.quad_rect(0)
	assert_vector(flat.position - lifted.position).is_equal_approx(
		Vector2(0.0, LIFT), Vector2(0.001, 0.001)
	)
	_tick_with(Effects.impact(Vector2i(5000, 12500), _weapon(&"rocket")))
	assert_vector(_effects.quad_rect(0).position).is_equal(_flat_effects.quad_rect(0).position)


func test_a_tracer_from_the_plateau_to_the_low_ground_slopes_with_the_relief() -> void:
	var shooter: Vector2i = Vector2i(9500, 4500)
	var target: Vector2i = Vector2i(9500, 11500)
	_tick_with(Effects.shot(shooter, target, _weapon(&"rifle")))
	assert_int(_effects.line_count()).is_equal(2)
	for line: int in 2:
		var from_up: Vector2 = _flat_effects.line_from(line) - _effects.line_from(line)
		var to_up: Vector2 = _flat_effects.line_to(line) - _effects.line_to(line)
		assert_float(to_up.y).is_equal_approx(0.0, 0.0001)  # The target stands low.
		assert_float(from_up.y).is_greater(0.0)  # The muzzle, near the shooter on the plateau.
		assert_float(from_up.y).is_less_equal(LIFT)
	var flash: Vector2 = _flat_effects.quad_rect(0).position - _effects.quad_rect(0).position
	assert_float(flash.y).is_greater(0.0)


func test_a_death_on_the_plateau_bursts_on_its_top() -> void:
	var tank: int = _runner.snapshot.type_ids.find(&"light_tank")
	if tank < 0:
		tank = 0
	_tick_with(Effects.died(Vector2i(22500, 14500), tank, 1, 1))
	assert_int(_effects.quad_count()).is_equal(1)
	var up: Vector2 = _flat_effects.quad_rect(0).position - _effects.quad_rect(0).position
	assert_vector(up).is_equal(Vector2(0.0, LIFT))


func test_a_crater_on_relief_lies_in_the_sorted_world_on_the_top() -> void:
	var decals: DecalLayer = auto_free(DecalLayer.new())
	add_child(decals)
	decals.crater_texture = ImageTexture.create_from_image(
		Image.create(8, 4, false, Image.FORMAT_RGBA8)
	)
	var at: Vector2 = IsoProjection.ground_to_px(5000, 3500) - Vector2(0.0, LIFT)
	assert_bool(decals.add_crater(at, 1500, Relief.LIFT_PX, _sort)).is_true()
	assert_int(decals.crater_count()).is_equal(1)
	assert_int(decals.lifted_crater_count()).is_equal(1)
	var crater: Sprite2D = decals.lifted_crater(0)
	assert_object(crater.get_parent().get_parent()).is_same(_sort)
	assert_bool((crater.get_parent() as Node2D).y_sort_enabled).is_true()
	# Its pit's ground point (the variant's anchor, P766) is drawn on `at`.
	var anchor: Vector2 = CraterRegions.anchor(DecalLayer.crater_variant(0))
	assert_vector(crater.position + (crater.offset + anchor) * crater.scale).is_equal_approx(
		at, Vector2(0.001, 0.001)
	)
	# The sort point: the flat front of its ground circle, half a diamond more and the pad.
	var front: float = (
		IsoProjection.ground_to_px(5000, 3500).y
		+ IsoProjection.ellipse_px(1500).y
		+ IsoProjection.HALF_H
		+ Relief.SORT_PAD_PX
	)
	assert_float(crater.position.y).is_equal_approx(front, 0.001)
	assert_bool(decals.add_crater(at, 1500)).is_true()  # Flat: in the decal layer, as before.
	assert_int(decals.lifted_crater_count()).is_equal(1)
	assert_int(decals.crater_count()).is_equal(2)
	decals.clear()
	assert_int(decals.crater_count()).is_equal(0)
