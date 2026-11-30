extends GdUnitTestSuite
## The Sell question's "last producer" on a snapshot built by hand (plan row P856, ADR 0063 section
## 7): a living own HQ vehicle (a type with `type_deploys_to` >= 0) means the building is not the
## last one, as another complete producer does. Types: 0 Headquarters (structures), 1 barracks
## (infantry), 2 power plant, 3 HQ vehicle (deploys into 0), 4 tank. Rows by id: 1 barracks of
## player 1, 2 power plant of player 1, 3 tank of player 1, 4 HQ vehicle of player 2.

const BARRACKS: int = 0
const VEHICLE_ROW: int = 4

var _snap: MatchSnapshot


func before_test() -> void:
	_snap = MatchSnapshot.new()
	_snap.type_produces = PackedInt32Array([World.Tab.STRUCTURES, World.Tab.INFANTRY, -1, -1, -1])
	_snap.type_deploys_to = PackedInt32Array([-1, -1, -1, 0, -1])
	_snap.unit_id = PackedInt32Array([1, 2, 3, 4])
	_snap.owner = PackedInt32Array([1, 1, 1, 2])
	_snap.type_index = PackedInt32Array([1, 2, 4, 3])
	_snap.hp = PackedInt32Array([500, 300, 200, 900])
	_snap.build_left = PackedInt32Array([0, 0, 0, 0])


## Adds an HQ vehicle of player 1 with `hp` and `mark` (`build_left`).
func _add_vehicle(hp: int, mark: int) -> void:
	_snap.unit_id.append(5)
	_snap.owner.append(1)
	_snap.type_index.append(3)
	_snap.hp.append(hp)
	_snap.build_left.append(mark)


func test_the_barracks_is_the_last_producer_without_a_vehicle() -> void:
	assert_bool(BuildingOrders.is_last_producer(_snap, BARRACKS, 1)).is_true()
	assert_bool(BuildingOrders.is_last_producer(_snap, 1, 1)).is_false()  # The plant produces none.


func test_a_living_own_hq_vehicle_means_it_is_not_the_last() -> void:
	_add_vehicle(400, 0)
	assert_bool(BuildingOrders.is_last_producer(_snap, BARRACKS, 1)).is_false()


func test_an_enemy_dead_or_marked_hq_vehicle_does_not_count() -> void:
	_snap.owner[3] = 2
	assert_bool(BuildingOrders.is_last_producer(_snap, BARRACKS, 1)).is_true()
	_add_vehicle(0, 0)
	assert_bool(BuildingOrders.is_last_producer(_snap, BARRACKS, 1)).is_true()
	_snap.hp[VEHICLE_ROW] = 400
	_snap.build_left[VEHICLE_ROW] = Deploy.DEPLOYED
	assert_bool(BuildingOrders.is_last_producer(_snap, BARRACKS, 1)).is_true()


## A snapshot without the deploy column (an older one) reads every type as no deployer.
func test_a_short_deploy_column_reads_as_no_deployer() -> void:
	_add_vehicle(400, 0)
	_snap.type_deploys_to = PackedInt32Array([-1, -1])
	assert_bool(BuildingOrders.is_last_producer(_snap, BARRACKS, 1)).is_true()
