extends GdUnitTestSuite
## Flyers over relief (ADR 0055 section 9, plan P687b): the rig node stands at the ground lift
## under the flyer, so its shadow (and a ring) lies on the plateau top, at z 19 over the sorted
## world; the hull glides to the new lift over a cliff edge by at most its travel, or
## `GLIDE_MIN_PX_PER_S`, and a tap picks the hull where it is drawn. Without relief nothing moves.
## Own fighter: unit 3 (row 2); the relief is support/lifted_relief.gd's.

const Air: GDScript = preload("res://tests/view/support/air_rig.gd")
const Buildings: GDScript = preload("res://tests/view/support/building_rig.gd")
const Relief32: GDScript = preload("res://tests/view/support/lifted_relief.gd")
const FIGHTER_ID: int = Air.FIGHTER_ID
const ROW: int = 2
const LIFT: float = float(Relief.LIFT_PX)

var _runner: MatchRunner
var _layer: AirLayer


func before_test() -> void:
	_runner = auto_free(Air.runner())
	_layer = auto_free(Air.layer(self, _runner))
	_layer.life = load("res://data/life_settings.tres").duplicate()
	_layer.life.reduced = true  # No bob: the heights are exact.
	var tiles: Array = []
	for y: int in 32:
		for x: int in 32:
			tiles.append(Vector2i(x, y))
	Buildings.see(_runner.snapshot, 1, tiles)


func after_test() -> void:
	CommandQueue.clear()


func _fly_to(x: int, y: int, delta: float = 0.0) -> AirLayer.Rig:
	var snap: MatchSnapshot = _runner.snapshot
	snap.pos_x[ROW] = x
	snap.prev_pos_x[ROW] = x
	snap.pos_y[ROW] = y
	snap.prev_pos_y[ROW] = y
	_layer._process(delta)
	return _layer.rig_of(FIGHTER_ID)


## The hull's drawn point, world px.
func _hull(rig: AirLayer.Rig) -> Vector2:
	return rig.position + rig.hull.position


func test_over_the_plateau_the_shadow_lies_on_the_top_and_the_hull_rises_with_it() -> void:
	_layer.world_sort.set_relief(Relief32.field())
	var rig: AirLayer.Rig = _fly_to(8500, 11500)  # Low ground first.
	var low_hull: float = rig.hull.position.y
	assert_vector(rig.position).is_equal(IsoProjection.ground_to_px(8500, 11500))
	rig = _fly_to(5000, 3500)  # A new frame far away: the glide covers it at once.
	var flat: Vector2 = IsoProjection.ground_to_px(5000, 3500)
	assert_vector(rig.position).is_equal(flat - Vector2(0.0, LIFT))
	assert_float(rig.shadow.position.y).is_equal(0.0)
	assert_int(rig.shadow.z_index + _layer.z_index).is_equal(AirLayer.Z_SHADOW_WALL)
	assert_float(rig.hull.position.y).is_equal(low_hull)  # As high over the top as over the grass.
	assert_vector(_layer.tap_point(FIGHTER_ID)).is_equal_approx(_hull(rig), Vector2(0.001, 0.001))
	rig = _fly_to(8500, 11500)
	assert_vector(rig.position).is_equal(IsoProjection.ground_to_px(8500, 11500))
	assert_int(rig.shadow.z_index + _layer.z_index).is_equal(WorldSort.Z_SHADOW)


func test_over_a_cliff_edge_the_shadow_drops_and_the_hull_glides() -> void:
	_layer.world_sort.set_relief(Relief32.field())
	var rig: AirLayer.Rig = _fly_to(17500, 3500)  # The rim of plateau A.
	var last_up: float = IsoProjection.ground_to_px(17500, 3500).y - _hull(rig).y
	var travel: float = IsoProjection.ground_to_px(100, 0).length()
	var gliding: bool = false
	for x: int in range(17600, 20001, 100):
		rig = _fly_to(x, 3500)
		var flat: Vector2 = IsoProjection.ground_to_px(x, 3500)
		var ground: float = float(_layer.world_sort.relief.lift_at(x, 3500))
		assert_vector(rig.position).is_equal(flat - Vector2(0.0, ground))  # The shadow's place.
		var up: float = flat.y - _hull(rig).y  # The hull over the flat ground.
		assert_float(absf(up - last_up)).is_less_equal(travel + 0.0001)
		gliding = gliding or (ground == 0.0 and rig.glide > 0.0)
		last_up = up
	assert_bool(gliding).is_true()
	assert_float(rig.glide).is_equal(0.0)


func test_a_hovering_flyer_settles_on_the_new_lift() -> void:
	_layer.world_sort.set_relief(Relief32.field())
	_fly_to(17500, 3500)
	var rig: AirLayer.Rig = _fly_to(18100, 3500)
	assert_float(rig.glide).is_greater(0.0)
	for _frame: int in 60:
		rig = _fly_to(18100, 3500, 1.0 / 60.0)
	assert_float(rig.glide).is_equal(0.0)


func test_a_ring_of_a_lifted_flyer_lies_on_the_top() -> void:
	_layer.world_sort.set_relief(Relief32.field())
	_fly_to(5000, 3500)
	_layer.set_selected(PackedInt32Array([FIGHTER_ID]))
	var rig: AirLayer.Rig = _fly_to(5000, 3500)
	assert_int(rig.ring.z_index).is_equal(AirLayer.Z_SHADOW_WALL)
	rig = _fly_to(8500, 11500)
	assert_int(rig.ring.z_index).is_equal(WorldSort.Z_RING)


func test_without_relief_a_flyer_stands_at_its_ground_point() -> void:
	var rig: AirLayer.Rig = _fly_to(5000, 3500)
	assert_vector(rig.position).is_equal(IsoProjection.ground_to_px(5000, 3500))
	assert_int(rig.ground).is_equal(0)
	assert_float(rig.glide).is_equal(0.0)
	assert_int(rig.shadow.z_index + _layer.z_index).is_equal(WorldSort.Z_SHADOW)


func test_lifted_flyer_frames_make_no_object() -> void:
	_layer.world_sort.set_relief(Relief32.field())
	_fly_to(17000, 3500)
	await await_idle_frame()
	await await_idle_frame()
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for step: int in 30:
		_fly_to(17000 + step * 100, 3500, 1.0 / 60.0)
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_float(after).is_equal(before)
