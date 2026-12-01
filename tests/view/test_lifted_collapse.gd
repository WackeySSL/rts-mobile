extends "res://tests/view/support/damage_suite.gd"
## The collapse of a building on relief (ADR 0055 section 9, plan P687b): its crater is laid on
## the plateau top in the sorted world as the sequence ends, so it is not drawn over the sinking
## picture; a building on the low ground keeps the crater of the DIED in the decal layer.
## Fixture: support/damage_suite.gd; building 1 at tile (4, 4) on plateau A of
## support/lifted_relief.gd, building 2 at (14, 14) on the low ground.

const Rig: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const Relief32: GDScript = preload("res://tests/view/support/lifted_relief.gd")


func before_test() -> void:
	_life = (load("res://data/life_settings.tres") as LifeSettings).duplicate() as LifeSettings
	_open(_pair() + [[1, 22, 4]])
	_layer.decals.crater_texture = ImageTexture.create_from_image(
		Image.create(8, 4, false, Image.FORMAT_RGBA8)
	)


func _kill(id: int) -> int:
	_runner.world.hp[_runner.world.index_of(id)] = 0
	_runner.run_ticks(1)
	_layer._process(0.0)
	return _runner.snapshot.tick


func _frame(died: int, ms: float) -> void:
	var ticks: float = (LifeClock.tick_ms(died) + ms) * float(Sim.TICK_RATE) / 1000.0
	Rig.at(_runner, floori(ticks), ticks - floorf(ticks))
	_layer._process(0.0)


func test_a_lifted_building_leaves_its_crater_on_the_top_as_the_collapse_ends() -> void:
	_sort.set_relief(Relief32.field())
	_layer._process(0.0)
	var entry: BuildingLayer.Entry = _layer._entries[1]
	assert_int(entry.lift).is_equal(Relief.LIFT_PX)
	var drawn: Vector2 = entry.node.position + entry.shift  # The plateau top under its centre.
	var died: int = _kill(1)
	assert_int(_layer.decals.crater_count()).is_equal(0)  # Not over the sinking picture.
	_frame(died, 500.0)
	assert_int(_layer.decals.crater_count()).is_equal(0)
	_frame(died, float(_life.collapse_end_ms) + 10.0)
	assert_int(_layer.collapse().count()).is_equal(0)
	assert_int(_layer.decals.lifted_crater_count()).is_equal(1)
	assert_int(_layer.decals.crater_count()).is_equal(1)
	var crater: Sprite2D = _layer.decals.lifted_crater(0)
	assert_object(crater.get_parent().get_parent()).is_same(_sort)
	# Its pit's ground point (its variant's anchor, P766) on the top under the building's centre.
	var anchor: Vector2 = CraterRegions.anchor(DecalLayer.crater_variant(1))
	assert_vector(crater.position + (crater.offset + anchor) * crater.scale).is_equal_approx(
		drawn, Vector2(0.001, 0.001)
	)
	assert_float(crater.position.y).is_greater(drawn.y + float(Relief.LIFT_PX))  # Sorts in front.


func test_a_building_on_the_low_ground_keeps_the_crater_of_the_died() -> void:
	_sort.set_relief(Relief32.field())
	_layer._process(0.0)
	var node: Node2D = _layer.building(2)
	_kill(2)
	assert_int(_layer.decals.crater_count()).is_equal(1)
	assert_int(_layer.decals.lifted_crater_count()).is_equal(0)
	var crater: Sprite2D = _layer.decals._craters.get_child(0)
	assert_vector(crater.position).is_equal(node.position)


func test_a_lifted_collapse_dropped_with_the_match_leaves_nothing() -> void:
	_sort.set_relief(Relief32.field())
	_layer._process(0.0)
	_kill(1)
	_runner.start()  # Another match.
	_layer._process(0.0)
	assert_int(_layer.collapse().count()).is_equal(0)
	assert_int(_layer.decals.crater_count()).is_equal(0)
