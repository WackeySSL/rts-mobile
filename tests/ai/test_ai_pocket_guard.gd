extends GdUnitTestSuite
## The pocket guard (plan row 210, `AiExitGuard.pockets`, `AiDifficultyDef.exit_guard_pockets`): no
## AI building, a radar or a refinery included, may close in the player's own ground units, its
## producers' spawn cells or the Headquarters' ring. A footprint whose open ring tiles are one run
## round it floods nothing; else one walk from the enemy estimate per class. The rig is
## `support/pocket_rig.gd`; every check runs from both seats on mirrored tiles and must answer
## alike.

const PocketRig: GDScript = preload("res://tests/ai/support/pocket_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")

const TWO: Vector2i = Vector2i(2, 2)
const GAP_PLANT: Vector2i = Vector2i(4, 1)
const NEAR_PLANT: Vector2i = Vector2i(6, 1)
const OPEN_PLANT: Vector2i = Vector2i(20, 2)
const IN_POCKET: Vector2i = Vector2i(1, 2)


## Every shipped level has the pocket guard on.
func test_the_shipped_levels_have_it_on() -> void:
	for level: String in Rig.LEVELS:
		assert_int(Rig.level_of(level).exit_guard_pockets).is_equal(1)


## A plant that fills the gap of a pocket where an own rifle squad stands is refused: no producer
## is in the pocket, so P1215-2 alone lets it pass. A plant beside the gap (one run of open ring
## tiles) and one out in the open are allowed and flood nothing.
func test_a_plant_that_walls_in_own_units_is_refused() -> void:
	for seat: int in [1, 2]:
		var world: World = PocketRig.world()
		PocketRig.unit(world, seat, "rifle_squad", IN_POCKET)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = PocketRig.economy(world, seat)
		assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, NEAR_PLANT, TWO))).is_false()
		assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, OPEN_PLANT, TWO))).is_false()
		assert_int(economy._exit.floods).is_equal(0)
		assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, GAP_PLANT, TWO))).is_true()
		assert_int(economy._exit.floods).is_greater(0)
		assert_int(economy._exit.skips).is_equal(1)
		for at: int in economy._exit._classes.size():  # The footprint is opened again.
			var move_class: int = economy._exit._classes[at]
			assert_array(economy._exit._costs[at]).is_equal(KnownGround.costs_of(view, move_class))
		var off: AiEconomy = PocketRig.economy(world, seat, 0)
		assert_bool(off._cuts_exit(view, plant, PocketRig.at(seat, GAP_PLANT, TWO))).is_false()


## A refinery is guarded too: one that fills the gap behind the squad is refused, and passes with
## `exit_guard_pockets` 0 (row 150 never guards a refinery).
func test_a_refinery_that_walls_in_own_units_is_refused() -> void:
	for seat: int in [1, 2]:
		var world: World = PocketRig.world()
		PocketRig.unit(world, seat, "rifle_squad", IN_POCKET)
		var refinery: int = AiRig.type_of(world, "refinery")
		var view: PlayerView = PlayerView.of(world, seat)
		var site: Vector2i = PocketRig.at(seat, Vector2i(4, 1), Vector2i(3, 3))
		assert_bool(PocketRig.economy(world, seat)._cuts_exit(view, refinery, site)).is_true()
		assert_bool(PocketRig.economy(world, seat, 0)._cuts_exit(view, refinery, site)).is_false()


## A squad already walled in (the gap is rock) is not guarded: it has nothing to lose. A plant
## between two rocks out in the open (its ring tiles in two runs, so it floods) splits nothing
## else, so it is allowed though the squad has no walk.
func test_a_unit_already_walled_in_is_not_guarded() -> void:
	for seat: int in [1, 2]:
		var rocks: Array[Vector2i] = [
			Vector2i(4, 1), Vector2i(4, 2), Vector2i(15, 5), Vector2i(18, 6)
		]
		var world: World = PocketRig.world(rocks)
		PocketRig.unit(world, seat, "rifle_squad", IN_POCKET)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = PocketRig.economy(world, seat)
		var site: Vector2i = PocketRig.at(seat, Vector2i(16, 5), TWO)
		assert_bool(economy._cuts_exit(view, plant, site)).is_false()
		assert_int(economy._exit.floods).is_greater(0)


## A unit is guarded for its own class only: the gap has a third tile of scrub, so a plant in the
## grass part closes the pocket to vehicles but not to FOOT, and a rifle squad in it keeps its
## walk: allowed. A light tank in it would be walled in: refused.
func test_a_unit_is_guarded_for_its_own_class() -> void:
	var scrubs: Array[Vector2i] = [Vector2i(4, 3)]
	var no_rock: Array[Vector2i] = []
	for seat: int in [1, 2]:
		for unit: String in ["rifle_squad", "light_tank"]:
			var world: World = PocketRig.world(no_rock, scrubs)
			PocketRig.unit(world, seat, unit, IN_POCKET)
			var plant: int = AiRig.type_of(world, "power_plant")
			var view: PlayerView = PlayerView.of(world, seat)
			var economy: AiEconomy = PocketRig.economy(world, seat)
			var refused: bool = economy._cuts_exit(view, plant, PocketRig.at(seat, GAP_PLANT, TWO))
			assert_bool(refused).is_equal(unit == "light_tank")


## The Headquarters' ring: rock round the Headquarters with a two-tile gap; a plant in the gap
## closes the ring off from the estimate and is refused, one beside it is not.
func test_a_plant_that_walls_in_the_headquarters_is_refused() -> void:
	var rocks: Array[Vector2i] = []
	for step: int in range(6, 13):
		for cell: Vector2i in [
			Vector2i(step, 6), Vector2i(step, 12), Vector2i(6, step), Vector2i(12, step)
		]:
			if cell != Vector2i(12, 8) and cell != Vector2i(12, 9) and not rocks.has(cell):
				rocks.append(cell)
	for seat: int in [1, 2]:
		var world: World = PocketRig.world(rocks)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = PocketRig.economy(world, seat)
		(
			assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, Vector2i(14, 2), TWO)))
			. is_false()
		)
		(
			assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, Vector2i(12, 8), TWO)))
			. is_true()
		)


## The local test: a footprint's open ring tiles in one run split nothing (open ground, against a
## wall); in two runs they may (across the gap).
func test_one_arc_is_one_run_of_open_ring_tiles() -> void:
	var world: World = PocketRig.world()
	var view: PlayerView = PlayerView.of(world, 1)
	var foot: int = World.MoveClass.FOOT
	var costs: PackedByteArray = KnownGround.costs_of(view, foot)
	var size: int = PocketRig.SIZE
	assert_bool(AiExitGuard._one_arc(costs, foot, OPEN_PLANT, TWO, size, size)).is_true()
	assert_bool(AiExitGuard._one_arc(costs, foot, Vector2i(5, 5), TWO, size, size)).is_true()
	assert_bool(AiExitGuard._one_arc(costs, foot, GAP_PLANT, TWO, size, size)).is_false()
