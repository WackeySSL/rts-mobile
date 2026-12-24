extends GdUnitTestSuite
## Row 283, part A: whether a wall is near is read again only when the unit may have left its tile,
## the walls changed or its rig is new. So what changes around a unit that stays on its tile, and a
## unit that leaves it without an order, must still show and hide its silhouette.

const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const FRAME_S: float = 1.0 / 60.0

var _arena: Node2D = null
var _calls: Array[String] = []
var _units: UnitLayer = null
var _walls: WallLayer = null
var _snap: MatchSnapshot = null
var _row: int = 0  ## An enemy unit with a silhouette, off every dock.
var _near: int = 0  ## A cell by a wall and, right of it, one that is not (`_away`).
var _away: int = 0


func before_test() -> void:
	_arena = ArenaRig.make(_calls)
	_arena.arena_kind = PerfHud.ARENA_BASES
	# No sounds: the audio server frees one that is cut off later, in the next suite's object count.
	_arena.get_node(^"BattleSounds").free()
	add_child(_arena)
	_arena.runner.paused = true
	_walls = _arena.wall_layer
	_walls._process(FRAME_S)
	_units = _arena.unit_layer
	_snap = _arena.runner.snapshot
	var player: int = FogLayer.local_player_of(_arena.runner)
	while _units._rigs[_row] == null or _snap.owner[_row] == player:
		_row += 1
	_near = 0
	while not (
		_walls.is_near(_near)
		and not _walls.is_near(_near + 1)
		and _near % _snap.map_cols < _snap.map_cols - 1
		and _arena.world_sort.relief.height[_near] == MapRelief.LOW
		and _arena.world_sort.relief.height[_near + 1] == MapRelief.LOW
	):
		_near += 1
	_away = _near + 1


func after_test() -> void:
	ArenaRig.close(self, _arena)
	_arena = null
	_units = null
	_walls = null
	_snap = null
	CommandQueue.clear()


func test_a_wall_that_rises_and_goes_by_a_unit_on_its_tile() -> void:
	for moving: bool in [false, true]:
		_put(_away, 300)
		_tick(_away, 300, 340 if moving else 300)
		_tick(_away, 340 if moving else 300, 380 if moving else 300)
		assert_bool(_shown()).is_false()
		_walls._near[_away] = 1
		_walls._cover += 1
		_tick(_away, 380 if moving else 300, 420 if moving else 300)
		assert_bool(_shown()).is_true()
		_walls._near[_away] = 0
		_walls._cover += 1
		_tick(_away, 420 if moving else 300, 460 if moving else 300)
		assert_bool(_shown()).is_false()


func test_the_fog_over_a_unit_on_its_tile_by_a_wall() -> void:
	_units.reveal_enemies = false
	var player: int = FogLayer.local_player_of(_arena.runner)
	var at: int = (player - 1) * _snap.fog.cells + _near
	for moving: bool in [false, true]:
		_snap.fog.visible[at] = 1
		_put(_near, 300)
		var x: int = 300
		for seen: int in [1, 0, 1, 0]:
			_snap.fog.visible[at] = seen
			_tick(_near, x, x + (40 if moving else 0))
			x += 40 if moving else 0
			assert_bool(_shown()).is_equal(seen == 1)


## Pushed over the border by its neighbours, a few milli-tiles a tick and with no order, and back.
func test_a_unit_pushed_over_its_tiles_border_without_an_order() -> void:
	_snap.order[_row] = World.Order.IDLE
	_put(_near, 980)
	assert_bool(_shown()).is_true()
	for x: int in [990, 999]:
		_tick(_near, _at(), x)
		assert_bool(_shown()).is_true()
	_tick(_near, 999, 1004)  # Into the next tile, by 5.
	assert_bool(_shown()).is_false()
	_tick(_near, 1004, 1007)
	assert_bool(_shown()).is_false()
	_tick(_near, 1007, 995)
	assert_bool(_shown()).is_true()


## On a border itself the cell is `MatchSnapshot.cell_of`'s to say.
func test_a_unit_on_a_tiles_border_shows_what_its_cell_says() -> void:
	for x: int in [999, 1000, 1001, 1000, 999]:
		_tick(_near, _at(), x)
		var cell: int = _snap.cell_of(_snap.pos_x[_row], _snap.pos_y[_row])
		assert_bool(_shown()).is_equal(_walls.is_near(cell))


func _shown() -> bool:
	return (_units._rigs[_row] as UnitRig).silhouette.on


## The unit's x in the tile of `_near`, milli-tiles.
func _at() -> int:
	return _snap.pos_x[_row] - _near % _snap.map_cols * World.MILLI_PER_TILE


## Stands the unit at `x` milli-tiles into cell `cell`, as if it had been there all along.
func _put(cell: int, x: int) -> void:
	_tick(cell, x, x)
	_tick(cell, x, x)


## A tick in which the unit went from `from` to `to` milli-tiles into cell `cell`, and two frames of
## it: the stagger may leave the unit's side of the first to the second.
func _tick(cell: int, from: int, to: int) -> void:
	var left: int = cell % _snap.map_cols * World.MILLI_PER_TILE
	_snap.prev_pos_x[_row] = left + from
	_snap.pos_x[_row] = left + to
	_snap.pos_y[_row] = cell / _snap.map_cols * World.MILLI_PER_TILE + 500
	_snap.prev_pos_y[_row] = _snap.pos_y[_row]
	_snap.tick += 1
	_units._process(FRAME_S)
	_units._process(FRAME_S)
