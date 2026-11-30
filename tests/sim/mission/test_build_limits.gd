extends GdUnitTestSuite
## Build limits (plan row P704, ADR 0056 section 10): `mission_allowed` holds one byte per player
## and type (`player * types + type`, all 1 without a mission). `Production.apply_queue`, a PLACE of
## a ready head and a PLACE of a site refuse a type the mission forbids the player: dropped and
## counted (`dropped_commands`) with the credits, the queues and the map as they were. Opening the
## byte again (what `ALLOW` does, P703) lets the same Command through. Another player is not
## touched. `PlayerView.own_allowed` gives the player's own bytes, and `structure_ready` follows
## `apply_place`, so a controller never sends a refused QUEUE or PLACE. The loader that zeroes the
## forbidden pairs is P701c's, so these cases write the bytes themselves.

const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const PlaceRig: GDScript = preload("res://tests/sim/support/place_rig.gd")
const SiteRig: GDScript = preload("res://tests/sim/support/site_rig.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const INFANTRY: int = World.Tab.INFANTRY
const STRUCTURES: int = World.Tab.STRUCTURES


## Sets the byte of (`player`, `type`): 0 forbids, 1 allows.
func _set_allowed(world: World, player: int, type: int, on: bool) -> void:
	world.mission_allowed[player * world.type_ids.size() + type] = 1 if on else 0


func test_without_a_mission_every_type_is_allowed_and_an_entry_past_the_array_too() -> void:
	var world: World = Rig.base()
	var types: int = world.type_ids.size()
	assert_int(world.mission_allowed.size()).is_equal((world.player_count + 1) * types)
	for player: int in world.player_count + 1:
		for type: int in types:
			assert_bool(Production.allowed(world, player, type)).is_true()
	assert_bool(Production.allowed(world, world.player_count + 5, 0)).is_true()
	assert_bool(Production.allowed(world, -1, 0)).is_true()
	assert_bool(Production.allowed(world, 1, -1)).is_true()
	var bare: World = World.new()  # Hand-built, no table: allowed.
	assert_bool(Production.allowed(bare, 1, 0)).is_true()
	_set_allowed(world, 1, 3, false)
	assert_bool(Production.allowed(world, 1, 3)).is_false()
	assert_bool(Production.allowed(world, 2, 3)).is_true()  # Per player.
	assert_bool(Production.allowed(world, 1, 2)).is_true()  # Per type.


func test_a_queue_of_a_forbidden_type_is_dropped_and_counted_and_allow_lets_it_through() -> void:
	var world: World = Rig.base()
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	_set_allowed(world, 1, rifle, false)
	Rig.step(world, [Rig.queue(world, 1, "rifle_squad")])
	assert_array([world.credits[1], world.dropped_commands]).is_equal([2000, 1])
	assert_array(Rig.items(world, 1, INFANTRY)).is_empty()
	Rig.step(world, [Rig.queue(world, 2, "rifle_squad")])  # Player 2 is not limited.
	assert_array(Rig.items(world, 2, INFANTRY)).is_equal([rifle])
	assert_int(world.dropped_commands).is_equal(1)
	_set_allowed(world, 1, rifle, true)  # ALLOW opens it.
	Rig.step(world, [Rig.queue(world, 1, "rifle_squad")])
	assert_array(Rig.items(world, 1, INFANTRY)).is_equal([rifle])
	assert_array([world.credits[1], world.dropped_commands]).is_equal([1900, 1])


## A head queued while it was allowed and forbidden afterwards stays ready and is not placed.
func test_a_place_of_a_ready_head_the_mission_forbids_now_is_dropped_and_the_head_stays() -> void:
	var world: World = PlaceRig.world()
	PlaceRig.ready(world, "power_plant")
	var plant: int = Worlds.type_of(world, "power_plant")
	var queue: int = PlaceRig.queue()
	var rows: int = world.unit_count()
	var spot: Vector2i = _open_spot(world, "power_plant")
	_set_allowed(world, 1, plant, false)
	Rig.step(world, [PlaceRig.place(spot.x, spot.y)])
	assert_array([world.queue_count[queue], world.unit_count(), world.dropped_commands]).is_equal(
		[1, rows, 1]
	)
	var goal: int = PlaceRig.build_ticks(world, "power_plant") * Production.PROGRESS_PER_TICK
	assert_int(world.queue_progress[queue]).is_equal(goal)
	_set_allowed(world, 1, plant, true)
	Rig.step(world, [PlaceRig.place(spot.x, spot.y)])
	assert_array([world.queue_count[queue], world.unit_count()]).is_equal([0, rows + 1])
	assert_int(world.dropped_commands).is_equal(1)


func test_a_place_of_a_site_of_a_forbidden_type_is_dropped_and_counted() -> void:
	var made: World = SiteRig.world()
	var plant: int = SiteRig.type_of(made, "power_plant")
	var credits: int = made.credits[1]
	var rows: int = made.unit_count()
	_set_allowed(made, 1, plant, false)
	assert_bool(SiteRig.apply(made, SiteRig.place(made, "power_plant", SiteRig.SPOT))).is_false()
	SiteRig.step(made, [SiteRig.place(made, "power_plant", SiteRig.SPOT)])
	assert_array([made.credits[1], made.unit_count(), made.dropped_commands]).is_equal(
		[credits, rows, 1]
	)
	assert_array(SiteRig.sites(made)).is_empty()
	_set_allowed(made, 1, plant, true)
	assert_bool(SiteRig.apply(made, SiteRig.place(made, "power_plant", SiteRig.SPOT))).is_true()
	assert_int(made.credits[1]).is_equal(credits - SiteRig.cost(made, "power_plant"))


## The view copies the player's own bytes only, and the ready head follows them.
func test_the_player_view_shows_its_own_allowed_types_and_the_ready_head_follows_them() -> void:
	var world: World = PlaceRig.world()
	PlaceRig.ready(world, "power_plant")
	var plant: int = Worlds.type_of(world, "power_plant")
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	var view: PlayerView = PlayerView.of(world, 1)
	for type: int in world.type_ids.size():
		assert_bool(view.own_allowed(type)).override_failure_message(str(type)).is_true()
	assert_bool(view.structure_ready()).is_true()
	_set_allowed(world, 2, rifle, false)  # The enemy's limit is not this player's.
	_set_allowed(world, 1, plant, false)
	view = PlayerView.of(world, 1)
	assert_bool(view.own_allowed(rifle)).is_true()
	assert_bool(view.own_allowed(plant)).is_false()
	assert_bool(view.structure_ready()).is_false()
	assert_bool(view.own_allowed(-1)).is_true()
	assert_bool(view.own_allowed(world.type_ids.size() + 3)).is_true()
	assert_bool(PlayerView.of(world, 2).own_allowed(rifle)).is_false()
	assert_bool(PlayerView.of(world, 2).own_allowed(plant)).is_true()
	assert_bool(PlayerView.new().own_allowed(plant)).is_true()  # No world: nothing forbidden.


## The first tile (col, line) from the top left where the type's PLACE is accepted (Placement OK).
func _open_spot(world: World, id: String) -> Vector2i:
	for line: int in world.map_rows:
		for col: int in world.map_cols:
			if PlaceRig.reason(world, id, col, line) == Placement.Reason.OK:
				return Vector2i(col, line)
	return Vector2i(-1, -1)
