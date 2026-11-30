extends GdUnitTestSuite
## The splash credit of the balance counter (ECO1s2, ADR 0064 section 7): a DIED row is credited,
## after a shot at it in its dying tick and a rupture, to the owner and the one gun type of a splash
## IMPACT of that tick (radius at +7 above 0, owner at +6) that is not the victim's and covers the
## DIED point, and before the row's last shooter. The synthetic cases write the records by hand and
## call `after_step`; the match case runs the sim with a shell that kills a bystander.

const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")
const Splash: GDScript = preload("res://tests/sim/test_combat_splash.gd")
const SHOT: int = World.Event.SHOT
const IMPACT: int = World.Event.IMPACT
const DIED: int = World.Event.DIED
const GUN: int = 0
const MARK: int = 1
const RADIUS: int = 1000
## Where the shell lands in these cases.
const AT: Vector2i = Vector2i(5000, 6000)

var _suite: Object
var _world: World


func before_test() -> void:
	_suite = Splash.new()
	_world = _suite._scene(RADIUS)
	# Row 2 (id 3): the victim. Row 3 (id 4): a second shooter of owner 1, of the mark type.
	_suite._put(_world, 2, MARK, 100, 0)
	_suite._put(_world, 1, MARK, 4000, 4000)


func after_test() -> void:
	_suite.free()


func test_a_splash_death_is_credited_to_the_shells_owner_and_gun_type() -> void:
	var counter: RefCounted = _counter()
	_step(counter, [_impact(1, RADIUS), _died(3, 100, 0)])
	assert_dict(counter.kills[1]).is_equal({"gun": 1})
	assert_dict(counter.kills[2]).is_empty()
	assert_dict(counter.lost[2]).is_equal({"light_mark": 1})
	assert_dict(counter.kills_by_layer[1]).is_equal({"ground": 1})


func test_a_shot_at_the_row_in_its_dying_tick_wins_over_a_splash() -> void:
	var counter: RefCounted = _counter()
	var shot: Array[int] = [SHOT, 4, 9000, 9000, 3, 0, AT.x, AT.y]
	_step(counter, [shot, _impact(1, RADIUS), _died(3, 100, 0)])
	assert_dict(counter.kills[1]).is_equal({"light_mark": 1})


func test_a_death_outside_the_radius_goes_to_the_last_shooter() -> void:
	var counter: RefCounted = _counter()
	var shot: Array[int] = [SHOT, 4, 9000, 9000, 3, 0, AT.x, AT.y]
	_step(counter, [shot])
	_world.tick += 1
	_step(counter, [_impact(1, RADIUS), _died(3, RADIUS + 1, 0)])
	assert_dict(counter.kills[1]).is_equal({"light_mark": 1})
	# With no shooter at all the death is credited to nobody.
	var fresh: RefCounted = _counter()
	_step(fresh, [_impact(1, RADIUS), _died(3, RADIUS + 1, 0)])
	assert_dict(fresh.kills[1]).is_empty()


func test_the_edge_is_inclusive_and_a_radius_of_zero_credits_nobody() -> void:
	var edge: RefCounted = _counter()
	_step(edge, [_impact(1, RADIUS), _died(3, 0, RADIUS)])
	assert_dict(edge.kills[1]).is_equal({"gun": 1})
	var off: RefCounted = _counter()
	_step(off, [_impact(1, 0), _died(3, 0, 0)])
	assert_dict(off.kills[1]).is_empty()
	assert_dict(off.lost[2]).is_equal({"light_mark": 1})


func test_a_splash_of_the_victims_own_player_credits_nobody() -> void:
	var counter: RefCounted = _counter()
	_step(counter, [_impact(2, RADIUS), _died(3, 100, 0)])
	assert_dict(counter.kills[1]).is_empty()
	assert_dict(counter.kills[2]).is_empty()


func test_a_splash_of_an_earlier_tick_credits_nothing() -> void:
	var counter: RefCounted = _counter()
	_step(counter, [_impact(1, RADIUS)])
	_world.tick += 1
	_step(counter, [_died(3, 100, 0)])
	assert_dict(counter.kills[1]).is_empty()


func test_a_match_with_a_splash_kill_credits_the_gun_and_the_hash_ignores_the_counter() -> void:
	var none: Array[Command] = []
	var counted: World = _kill_scene()
	var counter: RefCounted = _counter_of(counted)
	var plain: World = _kill_scene()
	for _tick: int in 12:
		counter.before_step(counted, none)
		Sim.step(counted, [])
		counter.after_step(counted)
		Sim.step(plain, [])
	assert_dict(counter.kills[1]).is_equal({"gun": 1})
	assert_dict(counter.lost[2]).is_equal({"light_mark": 1})
	assert_int(counted.state_hash()).is_equal(plain.state_hash())
	# The same match with splash off: the bystander lives and nobody is credited.
	var off: World = _kill_scene()
	off.splash_percent = 0
	var off_counter: RefCounted = _counter_of(off)
	for _tick: int in 12:
		Sim.step(off, [])
		off_counter.after_step(off)
	assert_dict(off_counter.kills[1]).is_empty()
	assert_dict(off_counter.lost[2]).is_empty()


## A shell that lands on the mark with a bystander (hp 40) 100 away: the splash share (50) kills it.
func _kill_scene() -> World:
	var world: World = _suite._scene(RADIUS)
	var near: int = _suite._put(world, 2, MARK, 100, 0)
	world.hp[near] = 40
	return world


func _counter() -> RefCounted:
	return _counter_of(_world)


func _counter_of(world: World) -> RefCounted:
	var counter: RefCounted = SmokeCount.new(2)
	counter.start(world)
	return counter


## Writes `records` as the step's events and reads them.
func _step(counter: RefCounted, records: Array) -> void:
	var events: PackedInt32Array = PackedInt32Array()
	for record: Array in records:
		events.append_array(PackedInt32Array(record))
	_world.events = events
	counter.after_step(_world)


## [IMPACT, shell, x, y, target, weapon, owner, radius] at the landing point.
func _impact(owner: int, radius: int) -> Array[int]:
	return [IMPACT, 1, AT.x, AT.y, 2, 0, owner, radius]


## The DIED record of row id `id` (owner 2, the mark type) at the landing point plus the offset.
func _died(id: int, dx: int, dy: int) -> Array[int]:
	return [DIED, id, AT.x + dx, AT.y + dy, MARK, 2, 0, 0]
