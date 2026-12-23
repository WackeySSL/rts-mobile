extends GdUnitTestSuite
## The TARGETING kernel against its GDScript twin where ATTACK rows fire on their way (row 279; ADR
## 0013 section 4), compared like test_targeting_lockstep.gd (targeting_lockstep_rig.gd): both end
## in the same full state, and the tally probe holds the twin to the rule worked out another way,
## also that the engagement pass steers an ATTACK row by its order alone. The cases of the rule are
## in tests/sim/test_fire_on_the_way.gd.
## - 300 seeded states of LayerWorlds' roster where most rows have an ATTACK order, one type has
##   ammo and one weapon a minimum range, one phase each.
## - 16 seeded fields under random waves that are attacks, 90 ticks.
## The floors are measured on the twin and set at about two thirds of the figure.

const Rig: GDScript = preload("res://tests/sim/support/targeting_lockstep_rig.gd")
const Orders: GDScript = preload("res://tests/sim/support/targeting_orders.gd")
const Layers: GDScript = preload("res://tests/sim/support/layer_worlds.gd")
const STATES: int = 300
const FIELDS: int = 16
const FIELD_TICKS: int = 90
## The 300 states, measured: 1,844 rows on their way, 249 of them took an enemy.
const FLOOR_WAYS: int = 1225
const FLOOR_SHOTS: int = 165
## The 16 fields, measured: 15,072 and 528.
const FLOOR_FIELD_WAYS: int = 10000
const FLOOR_FIELD_SHOTS: int = 350


func test_states_of_attacking_rows_match_after_one_phase() -> void:
	var total: Dictionary[StringName, int] = Rig.empty_tally()
	for salt: int in STATES:
		var rig: RefCounted = Rig.new().setup(_state.bind(salt), Rig.ONLY)
		assert_array(rig.problems).is_empty()
		assert_str(rig.once()).override_failure_message("state %d" % salt).is_empty()
		Rig.add_to(total, rig.tally())
	assert_int(total[&"ways"]).is_greater(FLOOR_WAYS)
	assert_int(total[&"way_shots"]).is_greater(FLOOR_SHOTS)


func test_fields_match_under_waves_of_attacks() -> void:
	var total: Dictionary[StringName, int] = Rig.empty_tally()
	for salt: int in FIELDS:
		var mask: int = Rig.WITH_PORTED if salt % 2 == 1 else Rig.ONLY
		var rig: RefCounted = Rig.new().setup(Layers.field.bind(4000 + salt, 90), mask)
		assert_array(rig.problems).is_empty()
		var found: String = rig.run(FIELD_TICKS, Orders.far_attacks.bind(10))
		assert_str(found).override_failure_message("field %d" % salt).is_empty()
		Rig.add_to(total, rig.tally())
	assert_int(total[&"ways"]).is_greater(FLOOR_FIELD_WAYS)
	assert_int(total[&"way_shots"]).is_greater(FLOOR_FIELD_SHOTS)


## A field with three rows in four on an ATTACK at a row of the other side.
static func _state(salt: int) -> World:
	var world: World = Layers.field(5000 + salt)
	world.prepare()
	world.type_ammo[Layers.ROCKET] = 2
	world.weapon_min_range[world.type_weapon[Layers.RIFLE]] = 1000
	var rng: DetRandom = DetRandom.create(salt, 44)
	for row: int in world.unit_count():
		var other: int = rng.next_int(world.unit_count())
		if rng.next_int(4) > 0 and world.owner[row] + world.owner[other] == 3:
			world.order[row] = World.Order.ATTACK
			world.order_target[row] = world.unit_id[other]
	return world
