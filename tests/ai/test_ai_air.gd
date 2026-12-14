extends "res://tests/ai/support/air_suite.gd"
## The air army (plan row P251, ADR 0036 section 14): bomber raids by target value and anti-air,
## the next raid only on full ammo, REPAIR under `air_retreat_percent`, fighters that guard the
## Headquarters and escort the raids on Hard, the levels' data and the view's shots getter.

const ENEMY_HQ: Vector2i = Vector2i(27500, 27500)

# --- Raids ---------------------------------------------------------------------------------------


func test_a_raid_takes_the_target_with_the_fewest_anti_air_before_the_dearest() -> void:
	var world: World = _air_base()
	var plant: int = AiRig.give(world, 2, "power_plant", 20, 30)
	AiRig.give(world, 2, "fossil_aa", 24, 24)  # Next to the Headquarters.
	var bombers: PackedInt32Array = _bombers(world, 2)
	var sent: Array[Command] = _think(world, "normal")
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].type).is_equal(Command.Type.ATTACK)
	assert_array(Array(sent[0].unit_ids)).is_equal(Array(bombers))
	assert_int(sent[0].target_id).is_equal(plant)


func test_on_a_tie_of_anti_air_and_value_the_lower_id_is_the_target() -> void:
	var world: World = _air_base()
	var first: int = AiRig.give(world, 2, "power_plant", 20, 30)
	AiRig.give(world, 2, "power_plant", 30, 20)
	AiRig.give(world, 2, "fossil_aa", 24, 24)  # The dearer Headquarters is guarded.
	_bombers(world, 2)
	assert_int(_think(world, "normal")[0].target_id).is_equal(first)


func test_without_anti_air_the_dearest_building_is_the_target() -> void:
	var world: World = _air_base()
	AiRig.give(world, 2, "power_plant", 20, 30)
	_bombers(world, 2)
	var sent: Array[Command] = _think(world, "normal")
	assert_int(sent[0].target_id).is_equal(_dearest_enemy_building(world))


func test_no_raid_with_too_few_bombers_or_one_short_of_ammo_or_one_out() -> void:
	var world: World = _air_base()
	var ids: PackedInt32Array = _bombers(world, 1)
	assert_int(_think(world, "normal").size()).is_equal(0)  # Normal raids with two.
	ids.append(_bombers(world, 1)[0])
	var row: int = world.index_of(ids[1])
	world.ammo[row] -= 1  # The next raid waits for full ammo.
	assert_int(_think(world, "normal").size()).is_equal(0)
	world.ammo[row] += 1
	assert_int(_think(world, "normal").size()).is_equal(1)
	# A bomber under the retreat share, or one not idle (flying home), is not ready.
	var other: int = world.index_of(ids[0])
	world.hp[other] = world.type_max_hp[world.type_index[other]] * 30 / 100
	assert_int(_think(world, "normal").size()).is_equal(0)
	world.hp[other] = world.type_max_hp[world.type_index[other]]
	world.order[other] = World.Order.MOVE
	assert_int(_think(world, "normal").size()).is_equal(0)
	world.order[other] = World.Order.IDLE
	# A third and fourth bomber are ready, but one of the first two is still out.
	_bombers(world, 2)
	world.order[row] = World.Order.ATTACK
	assert_int(_think(world, "normal").size()).is_equal(0)


# --- Retreat -------------------------------------------------------------------------------------


func test_a_damaged_aircraft_in_a_fight_goes_home_with_repair() -> void:
	var world: World = _air_base()
	var field: int = world.unit_id[AiRig.row_of(world, 1, "fossil_airfield")]
	var id: int = _bombers(world, 1)[0]
	var row: int = world.index_of(id)
	world.home[row] = field
	world.order[row] = World.Order.ATTACK
	var top: int = world.type_max_hp[world.type_index[row]]
	world.hp[row] = top * 41 / 100  # Above Normal's 40: nothing.
	assert_int(_think(world, "normal").size()).is_equal(0)
	world.hp[row] = top * 39 / 100
	var sent: Array[Command] = _think(world, "normal")
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].type).is_equal(Command.Type.REPAIR)
	assert_array(Array(sent[0].unit_ids)).is_equal([id])
	assert_int(sent[0].target_id).is_equal(field)
	world.order[row] = World.Order.IDLE  # Idle, the sim brings it home: no second REPAIR.
	assert_int(_think(world, "normal").size()).is_equal(0)


# --- Fighters ------------------------------------------------------------------------------------


func test_fighters_attack_the_nearest_enemy_aircraft_within_the_defence_radius() -> void:
	var world: World = _air_base()
	var fighters: PackedInt32Array = _fighters(world, 2)
	AiRig.add_unit_of(world, 2, "light_tank", 9500, 9500)  # The fighters cannot hit it.
	var far: int = AiRig.add_unit_of(world, 2, BOMBER, 14500, 14500)
	var near: int = AiRig.add_unit_of(world, 2, BOMBER, 12500, 12500)
	var sent: Array[Command] = _think(world, "normal")
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].type).is_equal(Command.Type.ATTACK)
	assert_array(Array(sent[0].unit_ids)).is_equal(Array(fighters))
	assert_int(sent[0].target_id).is_equal(near)
	world.pos_x[world.index_of(near)] = 30500  # It flies off: the next nearest.
	world.pos_y[world.index_of(near)] = 30500
	assert_int(_think(world, "normal")[0].target_id).is_equal(far)
	# Out of the twelve tiles round the Headquarters: no guard order.
	world.pos_x[world.index_of(far)] = 25500
	assert_int(_think(world, "normal").size()).is_equal(0)


func test_hard_fighters_escort_a_raid_and_normal_ones_stay() -> void:
	for level: String in ["normal", "hard"]:
		var world: World = _air_base()
		_bombers(world, 2)
		var fighters: PackedInt32Array = _fighters(world, 1)
		var sent: Array[Command] = _think(world, level)
		assert_int(sent.size()).is_equal(2 if level == "hard" else 1)
		if level == "hard":
			assert_int(sent[1].type).is_equal(Command.Type.ATTACK_MOVE)
			assert_array(Array(sent[1].unit_ids)).is_equal(Array(fighters))
			var target: int = world.index_of(sent[0].target_id)
			var at: Vector2i = Vector2i(world.pos_x[target], world.pos_y[target])
			assert_array([sent[1].target_x, sent[1].target_y]).is_equal([at.x, at.y])


func test_the_budget_holds_the_orders_back() -> void:
	var world: World = _air_base()
	_bombers(world, 2)
	var memory: AiMemory = _memory("fossil")
	memory.commands_left = 0
	assert_int(_think(world, "hard", memory).size()).is_equal(0)


# --- Levels and data -----------------------------------------------------------------------------


func test_easy_and_a_null_level_send_nothing() -> void:
	var world: World = _air_base()
	_bombers(world, 2)
	_fighters(world, 2)
	AiRig.add_unit_of(world, 2, BOMBER, 12500, 12500)
	assert_int(_think(world, "easy").size()).is_equal(0)
	var off: AiAir = AiAir.create(Rig.def_of("fossil"), null, 1)
	var out: Array[Command] = []
	var memory: AiMemory = _refreshed(world, _memory("fossil"))
	off.run(PlayerView.of(world, 1), memory, out)
	assert_int(out.size()).is_equal(0)


func test_the_levels_data() -> void:
	var fields: Array[String] = [
		"raid_size", "raid_aa_radius_tiles", "air_retreat_percent", "air_guard", "air_escort"
	]
	var want: Dictionary[String, Array] = {
		"easy": [0, 0, 0, 0, 0], "normal": [2, 6, 40, 1, 0], "hard": [2, 6, 50, 1, 1]
	}
	for level: String in want:
		var got: Array = []
		for field: String in fields:
			got.append(Rig.level_of(level).get(field))
		assert_array(got).override_failure_message(level).is_equal(want[level])


func test_the_view_tells_an_own_aircraft_its_missing_shots_and_nobody_else() -> void:
	var world: World = _air_base()
	var own: int = world.index_of(_bombers(world, 1)[0])
	var enemy: int = world.index_of(AiRig.add_unit_of(world, 2, BOMBER, 12500, 12500))
	var cap: int = world.type_ammo[world.type_index[own]]
	assert_int(cap).is_greater(0)
	assert_int(PlayerView.of(world, 1).row_ammo_short(own)).is_equal(0)
	world.ammo[own] = cap - 2
	assert_int(PlayerView.of(world, 1).row_ammo_short(own)).is_equal(2)
	assert_int(PlayerView.of(world, 1).row_ammo_short(enemy)).is_equal(PlayerView.MISSING)
	# A fighter has no shot cap: never short.
	var fighter: int = world.index_of(_fighters(world, 1)[0])
	assert_int(PlayerView.of(world, 1).row_ammo_short(fighter)).is_equal(0)
	world.mod_ammo[1 * world.type_ids.size() + world.type_index[fighter]] = 2  # Still no cap.
	assert_int(PlayerView.of(world, 1).row_ammo_short(fighter)).is_equal(0)
	# An upgrade's extra shots raise the cap (`mod_ammo`, as `Air` counts them).
	world.mod_ammo[1 * world.type_ids.size() + world.type_index[own]] = 1
	assert_int(PlayerView.of(world, 1).row_ammo_short(own)).is_equal(3)


# --- Helpers -------------------------------------------------------------------------------------


## `count` own idle bombers with full ammo over the airfield; their ids.
func _bombers(world: World, count: int) -> PackedInt32Array:
	return _aircraft(world, BOMBER, count)


## `count` own idle fighters over the airfield; their ids.
func _fighters(world: World, count: int) -> PackedInt32Array:
	return _aircraft(world, FIGHTER, count)


func _aircraft(world: World, id: String, count: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for at: int in count:
		var x: int = FIELD_TILE.x * World.MILLI_PER_TILE + 500 + at * 300
		ids.append(AiRig.add_unit_of(world, 1, id, x, FIELD_TILE.y * World.MILLI_PER_TILE + 500))
	return ids


## The intel's refresh of the think, then one air run of `level` for player 1.
func _think(world: World, level: String, memory: AiMemory = null) -> Array[Command]:
	var used: AiMemory = memory if memory != null else _memory("fossil")
	var air: AiAir = AiAir.create(Rig.def_of("fossil"), Rig.level_of(level), 1)
	var out: Array[Command] = []
	_refreshed(world, used)
	air.run(PlayerView.of(world, 1), used, out)
	return out


## The intel's refresh on a view that sees the whole map (every cell lit for both players).
func _refreshed(world: World, memory: AiMemory) -> AiMemory:
	world.fog.visible.fill(1)
	AiIntel.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1).refresh(
		PlayerView.of(world, 1), memory
	)
	return memory


## The id of player 2's building with the highest value (cost scaled by hp).
func _dearest_enemy_building(world: World) -> int:
	var view: PlayerView = PlayerView.of(world, 1)
	var best: int = 0
	var best_value: int = -1
	for row: int in world.unit_id.size():
		if world.owner[row] != 2 or world.type_foot_w[world.type_index[row]] <= 0:
			continue
		var value: int = AiIntel.value_at(view, world.type_index[row], world.hp[row])
		if value > best_value:
			best = world.unit_id[row]
			best_value = value
	return best
