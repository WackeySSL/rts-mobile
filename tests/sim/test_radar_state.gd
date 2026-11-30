extends GdUnitTestSuite
## The radar rule of ADR 0062 section 1 (plan row P841): `Radar.state` says whether a player's
## radar works at a stamp and, if not, why, in the order NONE, LOW_POWER, BLACKOUT; `Radar.required`
## is the data gate (no radar type: always ON); `MatchSnapshot.radar_state` is captured beside
## `radar_dark_until` and written in place. The rig is test_radar_dark.gd's: player 1 owns the Dusk
## Array (id 1) and a headquarters (id 2); player 2 owns a headquarters (id 3), radar A (id 4) and
## radar B (id 5). Power totals are set by hand, so each case states the power it needs.

const Strikes: GDScript = preload("res://tests/sim/support/strike_worlds.gd")
const TargetingRig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const ON: int = Radar.State.ON
const NONE: int = Radar.State.NONE
const LOW_POWER: int = Radar.State.LOW_POWER
const BLACKOUT: int = Radar.State.BLACKOUT
const RADAR_A: int = 4
const RADAR_B: int = 5
const STAMP: int = 100


## The rig's world; `radars` is how many of the two radars player 2 owns, and `radar` the flag the
## radar type carries (the frozen arena's copies carry none). Both players start with power to
## spare (made 100, used 30).
func _world(radars: int = 2, radar: bool = true) -> World:
	var hq: BuildingDef = Strikes._building("hq", 3, 1000)
	hq.produces = World.Tab.STRUCTURES
	var mast: BuildingDef = Strikes._building("mast", 2, 800)
	mast.power = -30
	mast.cost = 500
	mast.radar = radar
	var units: Array[UnitDef] = [Strikes._array(), hq, mast, Strikes._building("shed", 1, 2000)]
	var world: World = TargetingRig.world_of(units, Strikes.COLS, Strikes.ROWS, true, 2)
	world.fog.explored.fill(1)
	world.add_building(1, Strikes.type_of(world, "array"), 10, 2)
	world.add_building(1, Strikes.type_of(world, "hq"), 2, 8)
	world.add_building(2, Strikes.type_of(world, "hq"), 24, 14)
	if radars >= 1:
		world.add_building(2, Strikes.type_of(world, "mast"), 14, 9)
	if radars >= 2:
		world.add_building(2, Strikes.type_of(world, "mast"), 26, 2)
	for player: int in [1, 2]:
		_power(world, player, 100, 30)
	return world


func _power(world: World, player: int, made: int, used: int) -> void:
	world.power_made[player] = made
	world.power_used[player] = used


func _off(world: World, id: int, until: int) -> void:
	world.offline_until[world.index_of(id)] = until


func test_a_complete_online_powered_radar_is_on() -> void:
	var world: World = _world(1)
	assert_bool(Radar.required(world)).is_true()
	assert_int(Radar.state(world, 2, STAMP)).is_equal(ON)


func test_no_complete_radar_is_none_and_an_enemys_radar_does_not_count() -> void:
	assert_int(Radar.state(_world(0), 2, STAMP)).is_equal(NONE)
	# Player 1 owns no radar; player 2's two do not count for it.
	assert_int(Radar.state(_world(2), 1, STAMP)).is_equal(NONE)
	# A site is none, offline or not, and so is a site whose build was cancelled (still a site).
	var site: World = _world(1)
	site.build_left[site.index_of(RADAR_A)] = 5
	assert_int(Radar.state(site, 2, STAMP)).is_equal(NONE)
	# A sold radar leaves the rule (REMOVE takes the sold row in the same tick).
	var sold: World = _world(1)
	Strikes.step(sold, [Command.sell(2, RADAR_A)])
	assert_int(sold.index_of(RADAR_A)).is_equal(-1)
	_power(sold, 2, 100, 30)
	assert_int(Radar.state(sold, 2, sold.tick)).is_equal(NONE)
	# A lost one too.
	var lost: World = _world(1)
	lost.hp[lost.index_of(RADAR_A)] = 0
	lost.remove_dead()
	assert_int(Radar.state(lost, 2, STAMP)).is_equal(NONE)


func test_low_power_is_used_above_made_and_not_at_equal() -> void:
	var world: World = _world(1)
	_power(world, 2, 30, 30)
	assert_int(Radar.state(world, 2, STAMP)).is_equal(ON)
	_power(world, 2, 30, 31)
	assert_int(Radar.state(world, 2, STAMP)).is_equal(LOW_POWER)
	# The power is the player's own: player 2 low leaves nothing to player 1 (who has none: NONE).
	assert_int(Radar.state(world, 1, STAMP)).is_equal(NONE)


func test_none_comes_before_low_power() -> void:
	var world: World = _world(0)
	_power(world, 2, 0, 30)
	assert_int(Radar.state(world, 2, STAMP)).is_equal(NONE)


func test_every_complete_radar_offline_is_a_blackout_and_one_online_keeps_it_on() -> void:
	var world: World = _world(2)
	_off(world, RADAR_A, STAMP + 40)
	assert_int(Radar.state(world, 2, STAMP)).is_equal(ON)  # B is online.
	_off(world, RADAR_B, STAMP + 20)
	assert_int(Radar.state(world, 2, STAMP)).is_equal(BLACKOUT)
	# Online again at `offline_until` itself (B), not one tick before.
	assert_int(Radar.state(world, 2, STAMP + 19)).is_equal(BLACKOUT)
	assert_int(Radar.state(world, 2, STAMP + 20)).is_equal(ON)
	# A second radar finished during the blackout gives ON.
	var finished: World = _world(2)
	finished.build_left[finished.index_of(RADAR_B)] = 5
	_off(finished, RADAR_A, STAMP + 40)
	assert_int(Radar.state(finished, 2, STAMP)).is_equal(BLACKOUT)
	finished.build_left[finished.index_of(RADAR_B)] = 0
	assert_int(Radar.state(finished, 2, STAMP)).is_equal(ON)


func test_blacked_out_and_low_is_low_power_with_the_ring_still_running() -> void:
	var world: World = _world(1)
	_off(world, RADAR_A, STAMP + 40)
	_power(world, 2, 0, 30)
	assert_int(Radar.state(world, 2, STAMP)).is_equal(LOW_POWER)
	assert_int(Radar.dark_until(world, 2, STAMP)).is_equal(STAMP + 40)


func test_a_world_with_no_radar_type_is_always_on() -> void:
	var frozen: World = _world(1, false)
	assert_bool(Radar.required(frozen)).is_false()
	_off(frozen, RADAR_A, STAMP + 40)
	_power(frozen, 2, 0, 30)
	for player: int in [0, 1, 2]:
		assert_int(Radar.state(frozen, player, STAMP)).is_equal(ON)
	assert_int(Radar.state(_world(0, false), 2, STAMP)).is_equal(ON)


## The snapshot's `radar_state` is sized with `radar_dark_until` once per player count, follows
## the rule and is written in place by a later capture of the same snapshot object.
func test_the_capture_writes_radar_state_in_place() -> void:
	var world: World = _world(1)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = 1
	snap.capture(world, null)
	assert_int(snap.radar_state.size()).is_equal(world.player_count + 1)
	assert_array(snap.radar_state).is_equal([0, NONE, ON])
	var first: PackedInt32Array = snap.radar_state
	_off(world, RADAR_A, snap.tick + 10)
	snap.capture(world, null)
	assert_array(snap.radar_state).is_equal([0, NONE, BLACKOUT])
	assert_array(first).is_equal([0, NONE, BLACKOUT])  # Same buffer: written in place.
	_power(world, 2, 0, 30)
	snap.capture(world, null)
	assert_array(snap.radar_state).is_equal([0, NONE, LOW_POWER])
