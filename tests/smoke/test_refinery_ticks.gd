extends GdUnitTestSuite
## `refinery_ticks` (plan row 210 follow-up, report only): per refinery a player places after tick
## 0, the tick its row SPAWNED and the tick its site finished, so a refinery's delay reads as a
## number in the match record.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")


## A site is placed at one tick and done at the tick its `build_left` reaches 0; a refinery placed
## complete is done at once; one that dies as a site is -2, one still a site at the end -1; a
## plant is not a refinery.
func test_a_refinerys_placed_and_done_ticks_are_recorded() -> void:
	var world: World = Smoke.world_of(1, Smoke.FLATS)
	var counter: SmokeCount = SmokeCount.new(2)
	counter.start(world)
	var refinery: int = world.type_ids.find(&"refinery")
	var plant: int = world.type_ids.find(&"power_plant")
	assert_int(refinery).is_greater_equal(0)
	world.tick = 10
	world.events = PackedInt32Array()
	var site: int = Buildings.add(world, 1, refinery, 20, 20, false)
	var doomed: int = Buildings.add(world, 1, refinery, 26, 20, false)
	Buildings.add(world, 1, plant, 32, 20, false)
	assert_int(site).is_greater(0)
	assert_int(doomed).is_greater(0)
	for id: int in [site, doomed]:  # Work left, as `Production` gives a placed site.
		world.build_left[world.index_of(id)] = 30 * Production.PROGRESS_PER_TICK
	counter.after_step(world)
	world.tick = 11
	world.events = PackedInt32Array()
	Buildings.add(world, 2, refinery, 20, 30)
	counter.after_step(world)
	world.tick = 40
	world.events = PackedInt32Array()
	world.build_left[world.index_of(site)] = 0
	world.hp[world.index_of(doomed)] = 0
	world.remove_dead()
	world.events = PackedInt32Array()
	var late: int = Buildings.add(world, 1, refinery, 20, 36, false)
	world.build_left[world.index_of(late)] = 30 * Production.PROGRESS_PER_TICK
	counter.after_step(world)
	world.tick = 50
	world.events = PackedInt32Array()
	counter.after_step(world)
	var one: Dictionary = counter.player_counts(world, 1)["refinery_ticks"]
	assert_array(one["placed"]).is_equal([10, 10, 40])
	assert_array(one["done"]).is_equal([40, -2, -1])
	var two: Dictionary = counter.player_counts(world, 2)["refinery_ticks"]
	assert_array(two["placed"]).is_equal([11])
	assert_array(two["done"]).is_equal([11])
	assert_str(JSON.stringify(one)).contains('"done":[40,-2,-1]')
