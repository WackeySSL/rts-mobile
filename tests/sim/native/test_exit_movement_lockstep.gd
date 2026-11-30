extends GdUnitTestSuite
## The INTEGRATE lockstep of the drive-out (plan row P793, ADR 0060 section 3, ADR 0013 section 4):
## Worlds with hand-set `exit_left` and `exit_dir` rows, built twice (the GDScript twin and the C++
## kernel, through tests/sim/support/lockstep_rig.gd) and compared after every tick, the state hash
## and the full state of StateDiff. The rows leave in all four directions with 1 to 9 steps, from
## inside a rock band, in a crowd (real SEPARATION pushes), with orders that end, aim at rock or
## lie behind, and at the edge of the map (the clamp). The unit tests are in
## tests/sim/test_exit_movement.gd.

const LockstepRig: GDScript = preload("res://tests/sim/support/lockstep_rig.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const MOVE: int = World.Order.MOVE


func test_scripted_drive_outs_in_a_crowd_stay_in_lockstep() -> void:
	var rig: RefCounted = LockstepRig.new().setup(_crowd_world)
	assert_array(rig.problems).is_empty()
	assert_str(rig.run(40)).is_empty()
	# Every leaver finished its steps and the twin's side moved them.
	var world: World = rig.worlds[0]
	for row: int in 12:
		assert_int(world.exit_left[row]).override_failure_message("row %d" % row).is_equal(0)


func test_drive_outs_at_the_map_edge_stay_in_lockstep() -> void:
	var rig: RefCounted = LockstepRig.new().setup(_edge_world)
	assert_array(rig.problems).is_empty()
	assert_str(rig.run(12)).is_empty()


## 12 leavers in one tile cluster and 8 free units around them on a 16 x 16 map with a rock band in
## rows 7 and 8. Leaver `row` faces `row % 4`, has `1 + row % 9` steps and a MOVE order that is
## near, behind, over the band or none.
func _crowd_world() -> World:
	var rock: Array = []
	for column: int in 16:
		rock.append(Vector2i(column, 7))
		rock.append(Vector2i(column, 8))
	var world: World = GridWorld.from_rows(GridWorld.grass(16, 16, rock))
	for row: int in 20:
		world.add_unit(0, 0, 7000 + row % 5 * 90, 7000 + row / 5 * 120)
	for row: int in 12:
		world.exit_dir[row] = row % 4
		world.exit_left[row] = 1 + row % 9
		if row % 3 != 2:
			world.order[row] = MOVE
			world.goal_x[row] = [7300, 2000, 12000][row % 3]
			world.goal_y[row] = [7500, 12500, 7600][row % 3]
	return world


## Four leavers on the four edges of a 10 x 10 map, each leaving outwards: the clamp keeps them in.
func _edge_world() -> World:
	var world: World = GridWorld.from_rows(GridWorld.grass(10, 10))
	var spots: Array[Vector2i] = [
		Vector2i(5000, 9900), Vector2i(50, 5000), Vector2i(5000, 40), Vector2i(9990, 5000)
	]
	for index: int in 4:
		world.add_unit(0, 0, spots[index].x, spots[index].y)
		world.exit_dir[index] = index
		world.exit_left[index] = 3 + index
	return world
