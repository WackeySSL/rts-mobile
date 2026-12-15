extends GdUnitTestSuite
## PlayerView's rows (plan row P78, ADR 0020 section 1): which rows a player owns and sees, and that
## no getter answers for a row it does not. The crafted World of `view_worlds.gd` (real fog) gives
## each player rows it sees and rows it does not; the vision rule is `Targeting.sees` (visible now,
## not explored earlier), which a random World checks row by row. A row that stands on explored
## ground that is dark now (`ViewWorlds.darken` ends a row's sight) is its own case, crafted and
## random: stamping alone never separates the two. Stat, queue, placement and table cases are in
## test_player_view_state.gd.

const ViewWorlds: GDScript = preload("res://tests/sim/support/view_worlds.gd")
const TargetingWorlds: GDScript = preload("res://tests/sim/support/targeting_worlds.gd")
const BuildingWorlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const MISSING: int = PlayerView.MISSING


## The ids of the units in `rows`, in the order given.
func _ids(world: World, rows: PackedInt32Array) -> Array[int]:
	var found: Array[int] = []
	for row: int in rows:
		found.append(world.unit_id[row])
	return found


## Every getter of the view for `row`, as one array: the public columns, the own columns and the
## two parts of the position.
func _answers(view: PlayerView, row: int) -> Array[int]:
	var pos: Vector2i = view.row_pos(row)
	return [
		view.row_id(row),
		view.row_owner(row),
		view.row_type(row),
		pos.x,
		pos.y,
		view.row_hp(row),
		view.row_order(row),
		view.row_target(row),
		view._row_harvest_mode(row),
		view.row_home(row),
	]


func _missing_answers() -> Array[int]:
	var answers: Array[int] = []
	answers.resize(10)
	answers.fill(MISSING)
	return answers


func _in(list: PackedInt32Array, row: int) -> bool:
	return list.has(row)


## The rows of both lists, own first.
func _merge(first: PackedInt32Array, second: PackedInt32Array) -> Array[int]:
	var rows: Array[int] = []
	rows.append_array(first)
	rows.append_array(second)
	return rows


## The bulk columns (plan row P198) hold, at every own and seen row, what the row getters answer.
func test_the_column_arrays_agree_with_the_getters_at_every_own_and_seen_row() -> void:
	var world: World = ViewWorlds.crafted()
	for player: int in [1, 2]:
		var view: PlayerView = PlayerView.of(world, player)
		var rows: Array[int] = _merge(view.own_rows, view.seen_rows)
		assert_bool(rows.is_empty()).is_false()
		for row: int in rows:
			var pos: Vector2i = view.row_pos(row)
			var columns: Array[PackedInt32Array] = view.columns()
			assert_int(columns.size()).is_equal(PlayerView.Column.size())
			var got: Array[int] = []
			for column: PackedInt32Array in columns:
				got.append(column[row])
			var want: Array[int] = [
				view.row_id(row),
				view.row_owner(row),
				view.row_type(row),
				pos.x,
				pos.y,
				view.row_hp(row),
				view.row_build_left(row),
			]
			assert_array(got).append_failure_message("player %d row %d" % [player, row]).is_equal(
				want
			)


## `columns()` hands out copies (plan row P198): a write through one reaches neither the World, nor
## the getters of the view, nor a later view.
func test_a_write_through_the_columns_reaches_neither_the_world_nor_the_getters() -> void:
	var world: World = ViewWorlds.crafted()
	var view: PlayerView = PlayerView.of(world, 1)
	var live: Array[PackedInt32Array] = [
		world.unit_id,
		world.owner,
		world.type_index,
		world.pos_x,
		world.pos_y,
		world.hp,
		world.build_left
	]
	var kept: Array[PackedInt32Array] = []
	for column: PackedInt32Array in live:
		kept.append(column.duplicate())
	var row: int = view.own_rows[0]
	var answers: Array[int] = _answers(view, row)
	var columns: Array[PackedInt32Array] = view.columns()
	for column: PackedInt32Array in columns:
		for at: int in column.size():
			column[at] = 987654
	for index: int in live.size():
		assert_array(live[index]).append_failure_message("column %d" % index).is_equal(kept[index])
	assert_array(_answers(view, row)).is_equal(answers)
	var fresh: PlayerView = PlayerView.of(world, 1)
	for index: int in live.size():
		assert_array(fresh.columns()[index]).is_equal(kept[index])


func test_player_one_owns_three_rows_and_sees_three_of_the_others() -> void:
	var world: World = ViewWorlds.crafted()
	var view: PlayerView = PlayerView.of(world, 1)
	assert_array(_ids(world, view.own_rows)).is_equal(
		[ViewWorlds.HQ_1, ViewWorlds.RIFLE_1, ViewWorlds.HARVESTER_1]
	)
	assert_array(_ids(world, view.seen_rows)).is_equal(
		[ViewWorlds.NEAR_FOE, ViewWorlds.NEAR_HARVESTER, ViewWorlds.NEAR_NEUTRAL]
	)


func test_player_two_owns_four_rows_and_sees_only_the_far_neutral() -> void:
	var world: World = ViewWorlds.crafted()
	var view: PlayerView = PlayerView.of(world, 2)
	assert_array(_ids(world, view.own_rows)).is_equal(
		[ViewWorlds.HQ_2, ViewWorlds.NEAR_FOE, ViewWorlds.FAR_FOE, ViewWorlds.NEAR_HARVESTER]
	)
	assert_array(_ids(world, view.seen_rows)).is_equal([ViewWorlds.FAR_NEUTRAL])
	assert_int(view.player).is_equal(2)
	assert_int(view.tick).is_equal(world.tick)


func test_no_getter_returns_a_hidden_row() -> void:
	var world: World = ViewWorlds.crafted()
	var hidden: Dictionary[int, Array] = {
		1: [ViewWorlds.HQ_2, ViewWorlds.FAR_FOE, ViewWorlds.FAR_NEUTRAL],
		2: [ViewWorlds.HQ_1, ViewWorlds.RIFLE_1, ViewWorlds.HARVESTER_1, ViewWorlds.NEAR_NEUTRAL],
	}
	for player: int in hidden:
		var view: PlayerView = PlayerView.of(world, player)
		for id: int in hidden[player]:
			var row: int = world.index_of(id)
			assert_bool(_in(view.own_rows, row) or _in(view.seen_rows, row)).is_false()
			assert_array(_answers(view, row)).is_equal(_missing_answers())
			assert_int(view.row_of(id)).is_equal(MISSING)


func test_the_lists_are_ascending_disjoint_and_leave_out_exactly_the_hidden_rows() -> void:
	var world: World = ViewWorlds.crafted()
	for player: int in [1, 2]:
		var view: PlayerView = PlayerView.of(world, player)
		for list: PackedInt32Array in [view.own_rows, view.seen_rows]:
			for at: int in range(1, list.size()):
				assert_bool(list[at - 1] < list[at]).is_true()
		var listed: int = 0
		for row: int in world.unit_count():
			var own: bool = _in(view.own_rows, row)
			var seen: bool = _in(view.seen_rows, row)
			assert_bool(own and seen).is_false()
			assert_bool(own).is_equal(world.owner[row] == player)
			listed += 1 if own or seen else 0
			# The getters agree with the lists: an answer is a row's, or MISSING, never both.
			assert_bool(view.row_id(row) != MISSING).is_equal(own or seen)
		assert_int(listed).is_equal(view.own_rows.size() + view.seen_rows.size())


func test_the_public_columns_of_an_own_or_seen_row_are_the_worlds() -> void:
	var world: World = ViewWorlds.crafted()
	world.hp[world.index_of(ViewWorlds.NEAR_FOE)] = 7
	var view: PlayerView = PlayerView.of(world, 1)
	for row: int in _merge(view.own_rows, view.seen_rows):
		assert_int(view.row_id(row)).is_equal(world.unit_id[row])
		assert_int(view.row_owner(row)).is_equal(world.owner[row])
		assert_int(view.row_type(row)).is_equal(world.type_index[row])
		assert_int(view.row_hp(row)).is_equal(world.hp[row])
		assert_vector(view.row_pos(row)).is_equal(Vector2i(world.pos_x[row], world.pos_y[row]))
	assert_int(view.row_hp(world.index_of(ViewWorlds.NEAR_FOE))).is_equal(7)
	assert_int(view.row_owner(world.index_of(ViewWorlds.NEAR_NEUTRAL))).is_equal(0)
	assert_int(view.row_of(ViewWorlds.NEAR_FOE)).is_equal(world.index_of(ViewWorlds.NEAR_FOE))
	assert_int(view.row_of(ViewWorlds.HQ_1)).is_equal(world.index_of(ViewWorlds.HQ_1))


func test_the_own_columns_are_answered_for_own_rows_only() -> void:
	var world: World = ViewWorlds.crafted()
	var mine: int = world.index_of(ViewWorlds.HARVESTER_1)
	var theirs: int = world.index_of(ViewWorlds.NEAR_HARVESTER)
	world.order[mine] = World.Order.ATTACK_MOVE
	world.harvest_mode[mine] = World.HarvestMode.RETURN
	world.home[mine] = 41
	world.target[mine] = ViewWorlds.NEAR_FOE
	world.order[theirs] = World.Order.MOVE
	world.harvest_mode[theirs] = World.HarvestMode.MINE
	world.home[theirs] = 42
	world.target[theirs] = ViewWorlds.HQ_1
	var first: PlayerView = PlayerView.of(world, 1)
	assert_int(first.row_order(mine)).is_equal(PlayerView.Order.ATTACK_MOVE)
	assert_int(first._row_harvest_mode(mine)).is_equal(PlayerView.HarvestMode.RETURN)
	assert_int(first.row_home(mine)).is_equal(41)
	assert_int(first.row_target(mine)).is_equal(ViewWorlds.NEAR_FOE)
	# Player 1 sees the enemy harvester, but only its public columns.
	assert_int(first.row_id(theirs)).is_equal(ViewWorlds.NEAR_HARVESTER)
	assert_int(first.row_order(theirs)).is_equal(MISSING)
	assert_int(first._row_harvest_mode(theirs)).is_equal(MISSING)
	assert_int(first.row_home(theirs)).is_equal(MISSING)
	assert_int(first.row_target(theirs)).is_equal(MISSING)
	var second: PlayerView = PlayerView.of(world, 2)
	assert_int(second.row_order(theirs)).is_equal(PlayerView.Order.MOVE)
	assert_int(second._row_harvest_mode(theirs)).is_equal(PlayerView.HarvestMode.MINE)
	assert_int(second.row_home(theirs)).is_equal(42)
	assert_int(second.row_target(theirs)).is_equal(ViewWorlds.HQ_1)
	assert_int(second.row_order(mine)).is_equal(MISSING)
	assert_int(second.row_target(mine)).is_equal(MISSING)


func test_a_row_index_outside_the_table_answers_missing() -> void:
	var world: World = ViewWorlds.crafted()
	var view: PlayerView = PlayerView.of(world, 1)
	for row: int in [-1, -100, world.unit_count(), world.unit_count() + 1, 1 << 40]:
		assert_array(_answers(view, row)).is_equal(_missing_answers())


func test_row_of_answers_an_id_only_when_the_row_is_the_players() -> void:
	var world: World = ViewWorlds.crafted()
	var view: PlayerView = PlayerView.of(world, 1)
	for id: int in [0, -3, 10, 999, ViewWorlds.HQ_2, ViewWorlds.FAR_FOE, ViewWorlds.FAR_NEUTRAL]:
		assert_int(view.row_of(id)).is_equal(MISSING)
	for id: int in [ViewWorlds.HQ_1, ViewWorlds.NEAR_FOE, ViewWorlds.NEAR_NEUTRAL]:
		var row: int = view.row_of(id)
		assert_int(row).is_equal(world.index_of(id))
		assert_int(view.row_id(row)).is_equal(id)


func test_a_row_is_seen_by_the_cell_it_stands_in_now() -> void:
	var world: World = ViewWorlds.crafted()
	var far: int = world.index_of(ViewWorlds.FAR_FOE)
	var near: int = world.index_of(ViewWorlds.NEAR_FOE)
	assert_bool(_in(PlayerView.of(world, 1).seen_rows, far)).is_false()
	# Into the disc of the headquarters (tile (4, 6), 10 from its centre), and out of it.
	world.pos_x[far] = 4500
	world.pos_y[far] = 6500
	world.pos_x[near] = 16500
	world.pos_y[near] = 12500
	var view: PlayerView = PlayerView.of(world, 1)
	assert_bool(_in(view.seen_rows, far)).is_true()
	assert_bool(_in(view.seen_rows, near)).is_false()
	assert_int(view.row_pos(far).x).is_equal(4500)
	assert_int(view.row_pos(near).x).is_equal(MISSING)


func test_an_enemy_unit_and_building_on_ground_explored_earlier_but_dark_now_are_not_seen() -> void:
	var world: World = ViewWorlds.crafted()
	# A power plant of player 2 on tile (8, 5), 29 from the headquarters (49) and out of reach of
	# the rifle squad and the harvester, so that the headquarters alone shows it, as it shows the
	# enemy rifle squad on (9, 5).
	var plant_id: int = world.add_building(2, BuildingWorlds.type_of(world, "power_plant"), 7, 4)
	var plant: int = world.index_of(plant_id)
	var foe: int = world.index_of(ViewWorlds.NEAR_FOE)
	var lit: PlayerView = PlayerView.of(world, 1)
	for row: int in [foe, plant]:
		assert_bool(_in(lit.seen_rows, row)).is_true()
		assert_int(lit.row_id(row)).is_equal(world.unit_id[row])
	assert_int(lit.row_of(plant_id)).is_equal(plant)
	# The headquarters loses its sight. Nothing else of player 1 reaches the two rows, whose cells
	# stay explored (FogGrid never clears it) and are dark now.
	ViewWorlds.darken(world, world.index_of(ViewWorlds.HQ_1))
	var dark: PlayerView = PlayerView.of(world, 1)
	for row: int in [foe, plant]:
		assert_array(_fog_of(world, 1, row)).is_equal([false, true])
		var cell: int = world.cell_of(world.pos_x[row], world.pos_y[row])
		assert_bool(dark.is_explored(cell)).is_true()
		assert_bool(Targeting.sees(world, 1, world.pos_x[row], world.pos_y[row])).is_false()
		assert_bool(_in(dark.seen_rows, row)).is_false()
		assert_bool(_in(dark.own_rows, row)).is_false()
		assert_array(_answers(dark, row)).is_equal(_missing_answers())
		assert_int(dark.row_of(world.unit_id[row])).is_equal(MISSING)
	# What the rifle squad and the harvester still show stays seen, and the rows of player 1 stay
	# its own, lit or not.
	assert_array(_ids(world, dark.seen_rows)).is_equal(
		[ViewWorlds.NEAR_HARVESTER, ViewWorlds.NEAR_NEUTRAL]
	)
	assert_array(_ids(world, dark.own_rows)).is_equal(
		[ViewWorlds.HQ_1, ViewWorlds.RIFLE_1, ViewWorlds.HARVESTER_1]
	)


func test_a_neutral_row_on_ground_explored_earlier_but_dark_now_is_not_seen() -> void:
	var world: World = ViewWorlds.crafted()
	var neutral: int = world.index_of(ViewWorlds.NEAR_NEUTRAL)
	assert_bool(_in(PlayerView.of(world, 1).seen_rows, neutral)).is_true()
	# Every row of player 1 loses its sight: it sees nothing, and what it explored stays explored.
	for id: int in [ViewWorlds.HQ_1, ViewWorlds.RIFLE_1, ViewWorlds.HARVESTER_1]:
		ViewWorlds.darken(world, world.index_of(id))
	for id: int in [ViewWorlds.NEAR_FOE, ViewWorlds.NEAR_HARVESTER, ViewWorlds.NEAR_NEUTRAL]:
		assert_array(_fog_of(world, 1, world.index_of(id))).is_equal([false, true])
	var view: PlayerView = PlayerView.of(world, 1)
	assert_array(Array(view.seen_rows)).is_empty()
	assert_int(view.own_rows.size()).is_equal(3)
	assert_array(_answers(view, neutral)).is_equal(_missing_answers())
	assert_int(view.row_of(ViewWorlds.NEAR_NEUTRAL)).is_equal(MISSING)
	(
		assert_bool(view.is_explored(world.cell_of(world.pos_x[neutral], world.pos_y[neutral])))
		. is_true()
	)


func test_a_position_off_the_map_counts_for_its_nearest_edge_cell() -> void:
	var world: World = ViewWorlds.crafted()
	var far: int = world.index_of(ViewWorlds.FAR_FOE)
	var near: int = world.index_of(ViewWorlds.NEAR_FOE)
	# West of the map at y 2.5 tiles clamps to tile (0, 2), 10 from the headquarters; east of it to
	# tile (19, 2), far from every sight disc of player 1.
	world.pos_x[far] = -500
	world.pos_y[far] = 2500
	world.pos_x[near] = 30000
	world.pos_y[near] = 2500
	var view: PlayerView = PlayerView.of(world, 1)
	assert_bool(_in(view.seen_rows, far)).is_true()
	assert_bool(_in(view.seen_rows, near)).is_false()
	assert_bool(Targeting.sees(world, 1, world.pos_x[far], world.pos_y[far])).is_true()
	assert_bool(Targeting.sees(world, 1, world.pos_x[near], world.pos_y[near])).is_false()


## Whether `player` has found the cell of `row` and shows it now, as the fog says, not the view:
## [visible now, explored].
func _fog_of(world: World, player: int, row: int) -> Array[bool]:
	var cell: int = world.cell_of(world.pos_x[row], world.pos_y[row])
	return [world.fog.is_visible(player, cell), world.fog.is_explored(player, cell)]


## Every row of `world` against the rule for `player`: own exactly when owned, seen exactly when
## owned by another and `Targeting.sees` its cell. Returns how many rows of other owners stood on
## ground that the player has explored and cannot see now, which only a World whose rows lost
## their sight has (`ViewWorlds.darken`).
func _check_seen_rule(world: World, player: int) -> int:
	var view: PlayerView = PlayerView.of(world, player)
	var seen: int = 0
	var dark: int = 0
	for row: int in world.unit_count():
		var other: bool = world.owner[row] != player
		var sees: bool = Targeting.sees(world, player, world.pos_x[row], world.pos_y[row])
		assert_bool(_in(view.seen_rows, row)).is_equal(other and sees)
		assert_bool(_in(view.own_rows, row)).is_equal(not other)
		seen += 1 if other and sees else 0
		if other and not sees and _fog_of(world, player, row)[1]:
			dark += 1
	assert_int(view.seen_rows.size()).is_equal(seen)
	# A case that never sees, or always sees, would pass the loop above for nothing.
	assert_bool(seen > 0 and seen < world.unit_count() - view.own_rows.size()).is_true()
	return dark


func test_seen_is_targeting_sees_on_random_worlds_for_every_row_and_player() -> void:
	for salt: int in [3, 4]:
		var world: World = TargetingWorlds.short_sighted(salt, 30)
		# Two neutral rows, one anywhere and one in the middle of the map: the rule is the same.
		world.add_unit(0, 0, 3000, 2000)
		world.add_unit(0, 1, 15000, 10000)
		for player: int in [1, 2]:
			_check_seen_rule(world, player)


## A row on a tile border in the far half of the map reads the tile before the border (the half-turn
## rule of `FixedMath.centre_side`, ADR 0033), as `Targeting.sees` does, and a row on a near-half
## border reads the tile after it. The fog edge is set by hand on a 30 x 20 map: a column and a line
## seen on one side of the border and dark on the other, both ways round.
func test_seen_follows_the_far_half_border_rule_at_a_fog_edge() -> void:
	var world: World = TargetingWorlds.short_sighted(3, 30)
	var fog: FogGrid = world.fog
	var block: int = 0 * fog.cells
	# (x, y, the one visible cell, 1 when the row must be seen): the far-half borders x = 20000
	# (columns 19 | 20) and y = 12000 (lines 11 | 12) read the cell before them, so the cell after
	# is the one the floor would read; the near-half borders x = 10000 and y = 8000 read the cell
	# after them.
	var cases: Array[Vector4i] = [
		Vector4i(20000, 5500, 5 * 30 + 19, 1),
		Vector4i(20000, 6500, 6 * 30 + 20, 0),
		Vector4i(5500, 12000, 11 * 30 + 5, 1),
		Vector4i(6500, 12000, 12 * 30 + 6, 0),
		Vector4i(10000, 3500, 3 * 30 + 10, 1),
		Vector4i(12500, 8000, 7 * 30 + 12, 0),
		# On the centre lines x = 15000 (30 columns) and y = 10000 (20 lines), which are not past
		# the middle: the tile after the border is the read one, so the cell before it is not.
		Vector4i(15000, 5500, 5 * 30 + 15, 1),
		Vector4i(15000, 2500, 2 * 30 + 14, 0),
		Vector4i(2500, 10000, 10 * 30 + 2, 1),
		Vector4i(4500, 10000, 9 * 30 + 4, 0),
	]
	var rows: Array[int] = []
	for entry: Vector4i in cases:
		rows.append(world.index_of(world.add_unit(2, 0, entry.x, entry.y)))
		# Only the named cell is visible, and the cell the floor rule would read is dark.
		for cell: int in [entry.z, entry.z - 1, entry.z + 1, entry.z - 30, entry.z + 30]:
			fog.visible[block + cell] = 1 if cell == entry.z else 0
	var view: PlayerView = PlayerView.of(world, 1)
	for at: int in rows.size():
		var row: int = rows[at]
		var want: bool = cases[at].w == 1
		assert_bool(Targeting.sees(world, 1, world.pos_x[row], world.pos_y[row])).is_equal(want)
		assert_bool(_in(view.seen_rows, row)).is_equal(want)
	_check_seen_rule(world, 1)
	_check_seen_rule(world, 2)


func test_seen_is_visible_now_not_explored_on_random_worlds_whose_rows_lost_their_sight() -> void:
	for salt: int in [3, 4]:
		var world: World = TargetingWorlds.short_sighted(salt, 30)
		world.add_unit(0, 0, 3000, 2000)
		world.add_unit(0, 1, 15000, 10000)
		# A third of the stamped rows lose their sight, so that the cells they showed are explored
		# and dark: `Targeting.sees` and `explored` now disagree for some rows of every player.
		var rng: DetRandom = DetRandom.create(salt, 78)
		for row: int in world.unit_count():
			if rng.next_int(3) == 0:
				ViewWorlds.darken(world, row)
		for player: int in [1, 2]:
			assert_bool(_check_seen_rule(world, player) > 0).is_true()


func test_a_player_the_fog_has_no_block_for_sees_every_row_as_targeting_does() -> void:
	var world: World = ViewWorlds.crafted()
	for player: int in [0, 3]:
		var view: PlayerView = PlayerView.of(world, player)
		var others: int = 0
		for row: int in world.unit_count():
			assert_bool(Targeting.sees(world, player, world.pos_x[row], world.pos_y[row])).is_true()
			if world.owner[row] != player:
				others += 1
				assert_bool(_in(view.seen_rows, row)).is_true()
		assert_int(view.seen_rows.size()).is_equal(others)
	# The neutral player owns the two neutral rows and sees the other seven.
	assert_int(PlayerView.of(world, 0).own_rows.size()).is_equal(2)
	assert_int(PlayerView.of(world, 0).seen_rows.size()).is_equal(7)


func test_making_a_view_writes_nothing_to_the_world() -> void:
	var world: World = ViewWorlds.crafted()
	var hash_before: int = world.state_hash()
	var stats: PackedInt32Array = world.stats.duplicate()
	var rows_version: int = world.rows_version
	var first: PlayerView = PlayerView.of(world, 1)
	var second: PlayerView = PlayerView.of(world, 1)
	PlayerView.of(world, 2)
	assert_int(world.state_hash()).is_equal(hash_before)
	assert_array(Array(world.stats)).is_equal(Array(stats))
	assert_int(world.rows_version).is_equal(rows_version)
	# The same World and player give the same view, row for row.
	assert_array(Array(first.own_rows)).is_equal(Array(second.own_rows))
	assert_array(Array(first.seen_rows)).is_equal(Array(second.seen_rows))
