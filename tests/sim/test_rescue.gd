extends GdUnitTestSuite
## The refinery rescue price (plan row 238, `Rescue`): the rescue seat with no refinery, no
## harvester and fewer credits than a refinery costs buys one for the credits it has; everybody
## else pays the cost. Cancels and sales follow what was paid. `rescue_rig.gd` has the world.

const RescueRig: GDScript = preload("res://tests/sim/support/rescue_rig.gd")
const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const STRUCTURES: int = World.Tab.STRUCTURES


## One tick with `command`; true when it was applied (not counted as dropped).
func _applied(world: World, command: Command) -> bool:
	var dropped: int = world.dropped_commands
	Rig.step(world, [command])
	return world.dropped_commands == dropped


func test_the_rescue_seat_with_900_credits_queues_and_places_a_refinery_for_900() -> void:
	var world: World = RescueRig.world(1)
	assert_bool(_applied(world, RescueRig.queue(world))).is_true()
	assert_int(world.credits[1]).is_equal(0)
	assert_array([world.rescue_paid, world.rescue_id]).is_equal([RescueRig.CREDITS, 0])
	RescueRig.ready(world)
	assert_bool(_applied(world, RescueRig.place())).is_true()
	var rows: Array[int] = RescueRig.refineries(world)
	assert_array(rows).has_size(1)
	assert_int(world.rescue_id).is_equal(world.unit_id[rows[0]])
	assert_array(Rig.rows_of(world, 1, "harvester")).has_size(1)  # The free harvester came.


func test_with_no_credits_at_all_the_refinery_costs_nothing() -> void:
	var world: World = RescueRig.world(1)
	world.credits[1] = 0
	assert_bool(_applied(world, RescueRig.queue(world))).is_true()
	assert_array([world.credits[1], world.rescue_paid]).is_equal([0, 0])


func test_a_world_without_the_seat_refuses_the_refinery_as_before() -> void:
	var world: World = RescueRig.world(0)  # Normal, Hard, a mission, a lesson.
	assert_bool(_applied(world, RescueRig.queue(world))).is_false()
	assert_int(world.credits[1]).is_equal(RescueRig.CREDITS)
	assert_int(world.rescue_paid).is_equal(Rescue.NONE)


func test_a_harvester_a_refinery_or_a_refinery_site_closes_the_rescue() -> void:
	var harvested: World = RescueRig.world(1)
	harvested.add_unit(1, Worlds.type_of(harvested, "harvester"), 14500, 14500)
	var owned: World = RescueRig.world(1)
	owned.add_building(1, RescueRig.refinery(owned), 12, 1)
	var site: World = RescueRig.world(1)
	site.add_building(1, RescueRig.refinery(site), 12, 1)
	site.build_left[site.unit_count() - 1] = 100  # Under way.
	for world: World in [harvested, owned, site]:
		assert_bool(_applied(world, RescueRig.queue(world))).is_false()
		assert_int(world.credits[1]).is_equal(RescueRig.CREDITS)


## Money the player could get back closes the rescue: an item in any queue (the cheap refinery and
## a cancel would else turn a dear item back into credits) or a site of any type.
func test_a_queued_item_or_a_site_of_any_type_closes_the_rescue() -> void:
	var queued: World = RescueRig.world(1)
	Rig.step(queued, [Rig.queue(queued, 1, "power_plant")])
	assert_int(queued.queue_count[Rig.queue_of(1, STRUCTURES)]).is_equal(1)
	var site: World = RescueRig.world(1)
	site.add_building(1, Worlds.type_of(site, "power_plant"), 12, 1)
	site.build_left[site.unit_count() - 1] = 100
	for world: World in [queued, site]:
		var credits: int = world.credits[1]
		assert_bool(_applied(world, RescueRig.queue(world))).is_false()
		assert_int(world.credits[1]).is_equal(credits)


func test_another_player_than_the_seat_pays_the_cost() -> void:
	var world: World = RescueRig.world(1)
	world.credits[2] = RescueRig.CREDITS
	assert_bool(_applied(world, RescueRig.queue(world, 2))).is_false()
	assert_int(world.credits[2]).is_equal(RescueRig.CREDITS)
	var other: World = RescueRig.world(2)  # The seat on the computer's player: player 1 has none.
	assert_bool(_applied(other, RescueRig.queue(other))).is_false()


func test_enough_credits_pay_the_cost_and_leave_no_record() -> void:
	var world: World = RescueRig.world(1)
	world.credits[1] = RescueRig.cost(world)
	assert_bool(_applied(world, RescueRig.queue(world))).is_true()
	assert_array([world.credits[1], world.rescue_paid]).is_equal([0, Rescue.NONE])


func test_a_second_refinery_waits_for_the_cost_while_the_first_is_queued() -> void:
	var world: World = RescueRig.world(1)
	Rig.step(world, [RescueRig.queue(world)])
	world.credits[1] = 500
	assert_bool(_applied(world, RescueRig.queue(world))).is_false()
	assert_int(world.credits[1]).is_equal(500)


func test_cancel_gives_back_what_the_rescued_item_cost_and_the_cost_of_any_other() -> void:
	var world: World = RescueRig.world(1)
	Rig.step(world, [RescueRig.queue(world)])
	var cost: int = RescueRig.cost(world)
	world.credits[1] = cost
	Rig.step(world, [RescueRig.queue(world)])  # A second refinery at the full cost, slot 1.
	assert_int(world.credits[1]).is_equal(0)
	assert_bool(_applied(world, Command.cancel(1, STRUCTURES, 1))).is_true()
	assert_int(world.credits[1]).is_equal(cost)
	assert_int(world.rescue_paid).is_equal(RescueRig.CREDITS)
	assert_bool(_applied(world, Command.cancel(1, STRUCTURES, 0))).is_true()
	assert_int(world.credits[1]).is_equal(cost + RescueRig.CREDITS)
	assert_int(world.rescue_paid).is_equal(Rescue.NONE)


func test_selling_the_rescued_refinery_pays_its_share_of_what_was_paid() -> void:
	var world: World = RescueRig.world(1)
	RescueRig.ready(world)
	Rig.step(world, [RescueRig.place()])
	var row: int = RescueRig.refineries(world)[0]
	var id: int = world.unit_id[row]
	var before: int = world.credits[1]
	var wanted: int = Production.sale_refund(
		RescueRig.CREDITS,
		world.sell_refund_percent,
		world.hp[row],
		world.type_max_hp[world.type_index[row]]
	)
	assert_bool(_applied(world, Command.sell(1, id))).is_true()
	assert_int(world.credits[1]).is_equal(before + wanted)
	assert_int(wanted).is_less(
		Production.sale_refund(RescueRig.cost(world), world.sell_refund_percent, 1, 1)
	)
	assert_int(world.rescue_paid).is_equal(Rescue.NONE)


func test_another_refinery_sells_at_its_cost_and_the_record_stays() -> void:
	var world: World = RescueRig.world(1)
	RescueRig.ready(world)
	Rig.step(world, [RescueRig.place()])
	var rescued: int = world.rescue_id
	var other: int = world.add_building(1, RescueRig.refinery(world), 12, 1)
	var before: int = world.credits[1]
	assert_bool(_applied(world, Command.sell(1, other))).is_true()
	assert_int(world.credits[1]).is_equal(
		before + Production.sale_refund(RescueRig.cost(world), world.sell_refund_percent, 1, 1)
	)
	assert_array([world.rescue_paid, world.rescue_id]).is_equal([RescueRig.CREDITS, rescued])


func test_a_site_at_the_rescue_price_is_cancelled_for_its_share_of_what_was_paid() -> void:
	var world: World = RescueRig.world(1)
	assert_bool(_applied(world, RescueRig.place_site(world))).is_true()
	assert_int(world.credits[1]).is_equal(0)
	var row: int = RescueRig.refineries(world)[0]
	assert_array([world.rescue_paid, world.rescue_id]).is_equal(
		[RescueRig.CREDITS, world.unit_id[row]]
	)
	assert_bool(_applied(world, Command.cancel_build(1, world.unit_id[row]))).is_true()
	assert_int(world.credits[1]).is_equal(
		Production.refund(RescueRig.CREDITS, world.construct_refund_percent)
	)


## The seat is set up only before the first tick and only for a player of the world.
func test_the_seat_is_setup_only() -> void:
	var world: World = RescueRig.world(0)
	Rescue.set_seat(world, 3)  # Two players.
	assert_int(world.rescue_seat).is_equal(0)
	Rescue.set_seat(world, 1)
	assert_int(world.rescue_seat).is_equal(1)
	Rig.step(world)
	Rescue.set_seat(world, 0)
	assert_int(world.rescue_seat).is_equal(1)


## A world without the seat hashes as before the row: neither hash reads the three ints then. With
## the seat, both hashes do, and the record is state.
func test_the_hashes_read_the_rescue_only_while_the_seat_is_set() -> void:
	var off: World = RescueRig.world(0)
	var state: int = off.state_hash()
	var defs: int = off.defs_hash()
	off.rescue_paid = 5
	off.rescue_id = 7
	assert_array([off.state_hash(), off.defs_hash()]).is_equal([state, defs])
	var on: World = RescueRig.world(1)
	assert_int(on.defs_hash()).is_not_equal(defs)
	assert_int(on.state_hash()).is_not_equal(state)
	var seated: int = on.state_hash()
	on.rescue_paid = 5
	assert_int(on.state_hash()).is_not_equal(seated)
