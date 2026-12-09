extends "res://tests/view/support/damage_suite.gd"
## The head of a defence at KRITISK (row 114b, plan row114-head-dmg2): the head sprite swaps its
## base to `head_dmg2` with the picture, in the direction it faces and the sweep frame it shows,
## swaps back on a repair, and a sheet without the part keeps `head`. Fixture sheet: the damage
## rig's Barracks with `head` and `head_dmg2` (the Facet towers ship the part since P647b; the
## fixture keeps this suite independent of their art).

const WITH: Dictionary = {"head": true, "head_dmg2": true}


func before_test() -> void:
	_life = (load("res://data/life_settings.tres") as LifeSettings).duplicate() as LifeSettings
	_life.sweep_frames = 0  # The idle sweep has its own test below.


func test_the_head_part_is_head_dmg2_only_at_kritisk_on_a_sheet_that_has_it() -> void:
	var with: IsoSheetDef = Dmg.sheet(WITH)
	var plain: IsoSheetDef = Dmg.sheet({"head": true})
	for stage: int in [0, 1]:
		assert_str(BuildingDamage.head_part(with, stage)).is_equal("head")
	assert_str(BuildingDamage.head_part(with, 2)).is_equal("head_dmg2")
	for stage: int in [0, 1, 2]:
		assert_str(BuildingDamage.head_part(plain, stage)).is_equal("head")


func test_the_cost_has_one_more_write_for_a_head_that_changes_part() -> void:
	assert_int(BuildingDamage.cost(0, 2, false, true)).is_equal(6)
	assert_int(BuildingDamage.cost(1, 2, true, true)).is_equal(6)
	assert_int(BuildingDamage.cost(2, 0, false, true)).is_equal(4)
	assert_int(BuildingDamage.cost(0, 2, false)).is_equal(5)  # Unchanged without a head write.


func test_the_head_shows_head_dmg2_at_kritisk_and_head_again_on_a_repair() -> void:
	_open(_pair(), WITH)
	assert_that(_head(1).region_rect).is_equal(_frame(&"head", 6))
	_hit(1, 50)  # SKADET draws the intact picture: the head stays.
	assert_that(_head(1).region_rect).is_equal(_frame(&"head", 6))
	_hit(1, 10)
	assert_that(_head(1).region_rect).is_equal(_frame(&"head_dmg2", 6))
	assert_bool(_head(1).visible).is_true()
	_hit(1, 50)  # A repair over the line.
	assert_that(_head(1).region_rect).is_equal(_frame(&"head", 6))


func test_the_swap_costs_the_stage_writes_and_one_for_the_head() -> void:
	_open(_pair(), WITH)
	var writes: int = _layer.life_writes()
	_hit(1, 10)
	assert_int(_layer.life_writes() - writes).is_equal(BuildingDamage.cost(0, 2, false, true))
	assert_int(BuildingDamage.cost(0, 2, false, true)).is_less_equal(_life.damage_building_writes)
	writes = _layer.life_writes()
	_hit(1, 5)  # Still KRITISK: nothing to write.
	assert_int(_layer.life_writes()).is_equal(writes)


func test_a_head_turning_at_kritisk_stays_on_head_dmg2() -> void:
	_open(_pair(), WITH)
	_hit(1, 10)
	var snap: MatchSnapshot = _runner.snapshot
	snap.target_row[snap.index_of(1)] = snap.index_of(2)  # Building 2 stands south-east of it.
	for _frame: int in 10:
		_layer._process(0.05)
	var entry: BuildingLayer.Entry = _layer._entries[1]
	assert_int(entry.head_dir).is_not_equal(6)
	assert_that(_head(1).region_rect).is_equal(_frame(&"head_dmg2", entry.head_dir))
	assert_str(entry.head_part).is_equal("head_dmg2")


func test_the_swap_shows_the_sweep_frame_off_the_facing() -> void:
	_life.sweep_frames = 2
	_open(_pair(), WITH)
	var entry: BuildingLayer.Entry = _layer._entries[1]
	entry.idle.sweep = 1  # The head shows the frame after its facing when the swap comes.
	_hit(1, 10)
	var dir: int = posmod(entry.head_dir + entry.idle.sweep, UnitLayer.DIRECTIONS)
	assert_that(_head(1).region_rect).is_equal(_frame(&"head_dmg2", dir))


func test_a_hidden_building_swaps_the_head_when_it_is_shown_again() -> void:
	_open(_pair(), WITH, 1.0, false)
	Dmg.Rig.see(_runner.snapshot, 1, [Vector2i(14, 14)])
	_layer._process(0.0)
	Dmg.set_hp(_runner, 2, 10)
	_runner.run_ticks(1)
	Dmg.Rig.see(_runner.snapshot, 1, [Vector2i(14, 14)])
	_runner.ticked.emit(_runner.snapshot.tick)  # Shown, so queued.
	Dmg.Rig.see(_runner.snapshot, 1, [])  # Out of sight before the frame writes it.
	_layer._process(0.0)
	assert_that(_head(2).region_rect).is_equal(_frame(&"head", 6))
	Dmg.Rig.see(_runner.snapshot, 1, [Vector2i(14, 14)])
	_layer._process(0.0)
	assert_that(_head(2).region_rect).is_equal(_frame(&"head_dmg2", 6))


func test_a_sheet_without_head_dmg2_keeps_the_head_at_kritisk() -> void:
	_open(_pair(), {"head": true})
	var before: Rect2 = _head(1).region_rect
	var writes: int = _layer.life_writes()
	_hit(1, 10)
	assert_that(_head(1).region_rect).is_equal(before)
	assert_int(_layer.life_writes() - writes).is_equal(BuildingDamage.cost(0, 2, false))


func test_the_swap_leaves_the_heads_position_and_makes_no_node() -> void:
	_open(_pair(), WITH)
	var head: Sprite2D = _head(1)
	var at: Vector2 = head.position
	var nodes: int = _layer.building(1).get_child_count()
	_hit(1, 10)
	assert_vector(_head(1).position).is_equal(at)
	assert_object(_head(1)).is_same(head)
	assert_int(_layer.building(1).get_child_count()).is_equal(nodes)


func _head(id: int) -> Sprite2D:
	return _layer.building(id).get_node("Head") as Sprite2D


## The region of direction `dir` of `part` for player 1.
func _frame(part: StringName, dir: int) -> Rect2:
	return Rect2(_sort.atlas.region(Dmg.ART_ID, part, dir, 1))
