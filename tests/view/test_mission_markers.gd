extends GdUnitTestSuite
## The mission's marks (plan row P711b, ADR 0056 section 14) on the P701 rig: player 1's barracks,
## rifles 2 and 3; player 2's light tanks 4 to 6 and power plant 7, the group `target` of the
## objective `kill` (DESTROY_GROUP); the objective `collect` (DESTROY_ALL) names the area `yard`,
## tiles 9 to 11 by 9 to 10, and `hold` (hidden) names it too. MissionMarkers outlines the areas of
## the ACTIVE objectives, lifted on the relief, and rings a named target only while the local player
## sees it or remembers it; MinimapImage paints the same areas' borders. The rig's BONUS VISIT
## (`home`, then `yard`) adds its areas not visited yet (P723b); the other tests set it DONE. Driven
## through `refresh` on hand-made snapshots.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const KILL: int = 0
const HOLD: int = 1
const VISIT: int = 3
const COLLECT: int = 4
const PLANT: int = 7

var _runner: MatchRunner
var _units: UnitLayer
var _markers: MissionMarkers


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = Rig.scenario()
	_units = auto_free(UnitLayer.new())
	_units.world_sort = auto_free(WorldSort.new())
	_markers = auto_free(MissionMarkers.new())
	_markers.runner = _runner
	_markers.unit_layer = _units


func test_the_active_objectives_name_their_areas_once() -> void:
	var snap: MatchSnapshot = _snapshot(_world())
	assert_array(MissionMarkers.active_areas(snap)).is_equal([0])  # `collect` is ACTIVE.
	snap.mission_obj_state[HOLD] = MissionObjectiveDef.State.ACTIVE
	assert_array(MissionMarkers.active_areas(snap)).is_equal([0])  # Two objectives, one area.
	snap.mission_obj_state[HOLD] = MissionObjectiveDef.State.DONE
	snap.mission_obj_state[COLLECT] = MissionObjectiveDef.State.FAILED
	assert_array(MissionMarkers.active_areas(snap)).is_empty()


## P723b: an ACTIVE VISIT names its listed areas (`home` 1, then `yard` 0) that are not visited yet:
## bit k of its progress is its k-th listed area. Each new bit makes the outlines again.
func test_an_active_visit_names_its_unvisited_areas() -> void:
	var world: World = _world()
	var snap: MatchSnapshot = _snapshot(world, true)
	assert_array(Array(snap.mission_obj_list)).is_equal([1, 0])
	snap.mission_obj_state[COLLECT] = MissionObjectiveDef.State.DONE
	assert_array(MissionMarkers.active_areas(snap)).is_equal([0, 1])
	snap.mission_obj_progress[VISIT] = 1  # `home` visited.
	assert_array(MissionMarkers.active_areas(snap)).is_equal([0])
	snap.mission_obj_progress[VISIT] = 2  # Only `yard` visited.
	assert_array(MissionMarkers.active_areas(snap)).is_equal([1])
	snap.mission_obj_progress[VISIT] = 3
	assert_array(MissionMarkers.active_areas(snap)).is_empty()
	_runner.snapshot = _snapshot(world, true)
	_markers.refresh()
	var builds: int = _markers.builds
	_markers.refresh()
	assert_int(_markers.builds).is_equal(builds)
	_runner.snapshot.mission_obj_progress[VISIT] = 1
	_markers.refresh()
	assert_int(_markers.builds).is_equal(builds + 1)
	assert_int(_markers.outline_count()).is_equal(1)  # `yard` (collect's and the visit's) only.


## A second VISIT reads its own stretch of `mission_obj_list` (LIST_FIRST 2: `yard`), not the
## first's; a change of its bit alone makes the outlines again.
func test_a_second_visit_reads_its_own_list_entries() -> void:
	var snap: MatchSnapshot = _snapshot(_world(), true)
	var stride: int = MissionLoad.Obj.STRIDE
	var record: PackedInt32Array = snap.mission_objectives.slice(
		VISIT * stride, VISIT * stride + stride
	)
	record[MissionLoad.Obj.LIST_FIRST] = 2
	record[MissionLoad.Obj.LIST_COUNT] = 1
	snap.mission_objectives.append_array(record)
	snap.mission_obj_state.append(MissionObjectiveDef.State.ACTIVE)
	snap.mission_obj_progress.append(0)
	snap.mission_obj_list.append(0)
	snap.mission_obj_state[COLLECT] = MissionObjectiveDef.State.DONE
	snap.mission_obj_progress[VISIT] = 3  # The first VISIT is all visited.
	assert_array(MissionMarkers.active_areas(snap)).is_equal([0])
	_runner.snapshot = snap
	_markers.refresh()
	var builds: int = _markers.builds
	assert_int(_markers.outline_count()).is_equal(1)
	snap.mission_obj_progress[snap.mission_obj_progress.size() - 1] = 1
	_markers.refresh()
	assert_array([_markers.builds, _markers.outline_count()]).is_equal([builds + 1, 0])


## The yard's border: a point per tile corner, round the three by two tiles, closed.
func test_the_border_runs_round_the_area_through_every_tile_corner() -> void:
	var points: PackedVector2Array = MissionMarkers.border_points(_snapshot(_world()), 0)
	var tiles: Array[Vector2] = []
	for point: Vector2 in points:
		tiles.append(point / 1000.0)
	var expected: Array[Vector2] = [Vector2(9, 9), Vector2(10, 9), Vector2(11, 9), Vector2(12, 9)]
	expected.append_array([Vector2(12, 10), Vector2(12, 11), Vector2(11, 11), Vector2(10, 11)])
	expected.append_array([Vector2(9, 11), Vector2(9, 10), Vector2(9, 9)])
	assert_array(tiles).is_equal(expected)


## Each outline point is the ground point projected and lifted by the relief there: on a plateau
## under half the yard some points rise, the others stay on the ground.
func test_the_outline_follows_the_relief() -> void:
	var world: World = _world()
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(world.map_cols * world.map_rows)
	for line: int in range(6, 16):
		for col: int in range(11, 16):
			levels[line * world.map_cols + col] = MapRelief.HIGH
	var field: ReliefField = ReliefField.make(levels, world.map_cols, world.map_rows)
	_units.world_sort.set_relief(field)
	var snap: MatchSnapshot = _snapshot(world)
	_runner.snapshot = snap
	_markers.refresh()
	assert_int(_markers.outline_count()).is_equal(1)
	var line: PackedVector2Array = _markers.outlines()[0]
	var points: PackedVector2Array = MissionMarkers.border_points(snap, 0)
	var lifted: int = 0
	for at: int in points.size():
		var ground: Vector2i = Vector2i(points[at])
		var lift: int = field.lift_at(ground.x, ground.y)
		var px: Vector2 = IsoProjection.ground_to_px(ground.x, ground.y) - Vector2(0.0, lift)
		assert_vector(line[at]).override_failure_message(str(at)).is_equal(px)
		lifted += int(lift > 0)
	assert_int(lifted).is_between(1, points.size() - 1)


## The outlines are made again only when the objectives' states, the relief or the match change.
func test_the_outlines_are_rebuilt_only_on_a_change() -> void:
	var snap: MatchSnapshot = _snapshot(_world())
	_runner.snapshot = snap
	for _frame: int in 5:
		_markers.refresh()
	assert_int(_markers.builds).is_equal(1)
	var next: MatchSnapshot = _snapshot(_world())
	next.tick = 3
	_runner.snapshot = next
	_markers.refresh()
	assert_int(_markers.builds).is_equal(1)  # A new tick, the same states.
	next.mission_obj_state = next.mission_obj_state.duplicate()
	next.mission_obj_state[COLLECT] = MissionObjectiveDef.State.DONE
	_markers.refresh()
	assert_array([_markers.builds, _markers.outline_count()]).is_equal([2, 0])
	_units.world_sort.set_relief(ReliefField.new())
	_markers.refresh()
	assert_int(_markers.builds).is_equal(3)


## The plant gets a ring only while player 1 sees a cell of it, at the plant; out of sight, only at
## a last-seen record of it; never once `kill` is not ACTIVE.
@warning_ignore("integer_division")
func test_the_target_ring_follows_the_fog_rules() -> void:
	var world: World = _world()
	var row: int = world.index_of(PLANT)
	var snap: MatchSnapshot = _snapshot(world)
	assert_bool(BuildingLayer.is_seen(snap, 1, snap.index_of(PLANT))).is_false()
	assert_int(_rings(snap, 1)).is_equal(0)  # Unseen, never seen.
	var seen: MatchSnapshot = _snapshot(world)
	var foot: Rect2i = BuildingLayer.footprint_of(seen, seen.index_of(PLANT))
	seen.fog.visible[foot.position.y * world.map_cols + foot.position.x] = 1
	assert_int(_rings(seen, 2)).is_equal(1)
	var at: Vector2 = IsoProjection.ground_to_px(world.pos_x[row], world.pos_y[row])
	assert_vector(_markers.ring_centre(0)).is_equal(at)
	var remembered: MatchSnapshot = _snapshot(world)
	var cap: int = remembered.ghost_id.size() / remembered.ghost_count.size()
	var cell: int = 3 * world.map_cols + 4
	remembered.ghost_count[1] = 1
	remembered.ghost_id[cap] = PLANT
	remembered.ghost_cell[cap] = cell
	remembered.ghost_type[cap] = world.type_index[row]
	assert_int(_rings(remembered, 3)).is_equal(1)
	# Where GhostMemoryLayer draws the ghost: the cell's middle on an odd side, its corner on an
	# even one.
	var type: int = world.type_index[row]
	var ghost: Vector2i = Vector2i(
		4000 + (world.type_foot_w[type] % 2) * 500, 3000 + (world.type_foot_h[type] % 2) * 500
	)
	assert_vector(_markers.ring_centre(0)).is_equal(IsoProjection.ground_to_px(ghost.x, ghost.y))
	var done: MatchSnapshot = _snapshot(world)
	done.fog.visible[foot.position.y * world.map_cols + foot.position.x] = 1
	done.mission_obj_state[KILL] = MissionObjectiveDef.State.DONE
	assert_int(_rings(done, 4)).is_equal(0)


func test_nothing_is_drawn_without_a_mission() -> void:
	var plain: ScenarioDef = Rig.scenario()
	plain.mission = null
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(World.from_scenario(plain, DetRandom.create(1, DetRandom.STREAM_SIM)), null)
	_runner.snapshot = snap
	_markers.refresh()
	assert_array([_markers.outline_count(), _markers.ring_count()]).is_equal([0, 0])


## The radar paints the yard's border cells light, whatever the fog, until no ACTIVE objective
## names the yard.
func test_the_radar_paints_the_active_areas_border() -> void:
	var colours: Dictionary[StringName, Color] = auto_free(MapView.new()).colors
	var light: Color = MinimapImage.AREA_MARK
	var snap: MatchSnapshot = _snapshot(_world())
	var picture: MinimapImage = MinimapImage.new()
	picture.terrain_colours = colours
	assert_bool(picture.update(snap, 1)).is_true()
	assert_bool(picture.image().get_pixel(9, 9).is_equal_approx(light)).is_true()
	assert_bool(picture.image().get_pixel(8, 8).is_equal_approx(light)).is_false()
	var other: MinimapImage = MinimapImage.new()
	other.terrain_colours = colours
	snap.mission_obj_state[COLLECT] = MissionObjectiveDef.State.DONE
	assert_bool(other.update(snap, 1)).is_true()
	assert_bool(other.image().get_pixel(9, 9).is_equal_approx(light)).is_false()
	var visiting: MinimapImage = MinimapImage.new()
	visiting.terrain_colours = colours
	assert_bool(visiting.update(_snapshot(_world(), true), 1)).is_true()
	assert_bool(visiting.image().get_pixel(0, 0).is_equal_approx(light)).is_true()  # `home`.


## How many rings a refresh finds on `snap` at `tick` (a new tick makes it look again).
func _rings(snap: MatchSnapshot, tick: int) -> int:
	snap.tick = tick
	_runner.snapshot = snap
	_markers.refresh()
	return _markers.ring_count()


func _world() -> World:
	return World.from_scenario(Rig.scenario(), DetRandom.create(1, DetRandom.STREAM_SIM))


## `world`'s snapshot; the rig's BONUS VISIT (`home`, `yard`) is set DONE unless `visit` is true, so
## the other tests see the area objectives alone.
func _snapshot(world: World, visit: bool = false) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	if not visit:
		snap.mission_obj_state[VISIT] = MissionObjectiveDef.State.DONE
	return snap
