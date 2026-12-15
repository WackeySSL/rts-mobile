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


## Every shipped level has the pocket guard on, at 200 tiles.
func test_the_shipped_levels_have_it_on() -> void:
	for level: String in Rig.LEVELS:
		assert_int(Rig.level_of(level).exit_guard_pockets).is_equal(200)


## A plant that fills the gap of a pocket where an own rifle squad stands is refused: no producer
## is in the pocket, so P1215-2 alone lets it pass. A plant beside the gap (one run of open ring
## tiles) and one out in the open are allowed and fill nothing.
func test_a_plant_that_walls_in_own_units_is_refused() -> void:
	for seat: int in [1, 2]:
		var world: World = PocketRig.world()
		PocketRig.unit(world, seat, "rifle_squad", IN_POCKET)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = PocketRig.economy(world, seat)
		assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, NEAR_PLANT, TWO))).is_false()
		assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, OPEN_PLANT, TWO))).is_false()
		assert_int(economy._exit.fills).is_equal(0)
		assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, GAP_PLANT, TWO))).is_true()
		assert_int(economy._exit.fills).is_greater(0)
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
		var site: Vector2i = PocketRig.at(seat, Vector2i(5, 1), Vector2i(3, 3))  # Placement's OK.
		assert_bool(PocketRig.economy(world, seat)._cuts_exit(view, refinery, site)).is_true()
		assert_bool(PocketRig.economy(world, seat, 0)._cuts_exit(view, refinery, site)).is_false()


## A squad already walled in (the gap is rock) is not guarded: it has nothing to lose. A plant
## between two rocks out in the open (its ring tiles in two runs, so it fills) splits nothing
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
		assert_int(economy._exit.fills).is_greater(0)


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


## A pocket is a region of at most `exit_guard_pockets` tiles: with the guard at 15 the squad's
## 16-tile corner pocket counts as open ground, so the gap plant passes; at 16 it is refused.
func test_a_region_past_the_budget_is_open_ground() -> void:
	for seat: int in [1, 2]:
		var world: World = PocketRig.world()
		PocketRig.unit(world, seat, "rifle_squad", IN_POCKET)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var gap: Vector2i = PocketRig.at(seat, GAP_PLANT, TWO)
		assert_bool(PocketRig.economy(world, seat, 15)._cuts_exit(view, plant, gap)).is_false()
		assert_bool(PocketRig.economy(world, seat, 16)._cuts_exit(view, plant, gap)).is_true()


## A plant on an own barracks' spawn tile is refused (lens 1 of #1220): its ring is one run, so the
## pocket test passes it, but the spawn cell's corridor check still runs.
func test_a_plant_on_a_barracks_exit_is_refused() -> void:
	for seat: int in [1, 2]:
		var world: World = PocketRig.world()
		var origin: Vector2i = PocketRig.at(seat, Vector2i(12, 2), TWO)
		AiRig.give(world, seat, "barracks", origin.x, origin.y)
		var view: PlayerView = PlayerView.of(world, seat)
		var barracks: int = AiRig.type_of(world, "barracks")
		var exit: int = AiSiteMath.exit_cell(view, barracks, origin)
		var plant: int = AiRig.type_of(world, "power_plant")
		var site: Vector2i = Vector2i(exit % PocketRig.SIZE, exit / PocketRig.SIZE)
		if seat == 2:
			site -= Vector2i(1, 1)  # The plant's far corner on the exit, as seat 1's near one.
		var economy: AiEconomy = PocketRig.economy(world, seat)
		assert_bool(economy._cuts_exit(view, plant, site)).is_true()


## The Headquarters' ring stays guarded with the pocket guard on: rock round the Headquarters with a
## two-tile gap; a plant in the gap closes the ring off from the estimate and is refused (as row
## 150 alone refuses it), one beside it is not.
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
		var gap: Vector2i = PocketRig.at(seat, Vector2i(12, 8), TWO)
		assert_bool(economy._cuts_exit(view, plant, gap)).is_true()
		assert_bool(PocketRig.economy(world, seat, 0)._cuts_exit(view, plant, gap)).is_true()


## Lens 2 of #1220: a plant that covers an own barracks' spawn cell is refused, though its ring is
## one run (rock on the barracks' exit (13, 10) and round its next ring tiles, so the spawn cell is
## (13, 9) and a unit would move on to (15, 8), with no walk). P1215-2 alone refuses it too.
func test_a_plant_on_a_spawn_cell_is_refused() -> void:
	var rocks: Array[Vector2i] = [
		Vector2i(13, 10), Vector2i(14, 8), Vector2i(15, 7), Vector2i(16, 8)
	]
	for seat: int in [1, 2]:
		var world: World = PocketRig.world(rocks)
		var origin: Vector2i = PocketRig.at(seat, Vector2i(14, 9), TWO)
		AiRig.give(world, seat, "barracks", origin.x, origin.y)
		var view: PlayerView = PlayerView.of(world, seat)
		var barracks: int = AiRig.type_of(world, "barracks")
		var foot: int = World.MoveClass.FOOT
		var costs: PackedByteArray = KnownGround.costs_of(view, foot)
		var spawn: Vector2i = PocketRig.at(seat, Vector2i(13, 9), Vector2i.ONE)
		assert_int(AiSiteMath.spawn_cell(view, barracks, origin, costs, foot)).is_equal(
			spawn.y * PocketRig.SIZE + spawn.x
		)
		var plant: int = AiRig.type_of(world, "power_plant")
		var site: Vector2i = PocketRig.at(seat, Vector2i(12, 8), TWO)
		assert_bool(PocketRig.economy(world, seat)._cuts_exit(view, plant, site)).is_true()
		assert_bool(PocketRig.economy(world, seat, 0)._cuts_exit(view, plant, site)).is_true()


## A plant that covers the last open cells of the Headquarters' ring is refused outright, with no
## fill: rock on every other ring cell.
func test_a_plant_on_the_last_ring_cells_is_refused() -> void:
	var rocks: Array[Vector2i] = []
	for step: int in range(7, 12):
		for cell: Vector2i in [
			Vector2i(step, 7), Vector2i(step, 11), Vector2i(7, step), Vector2i(11, step)
		]:
			if cell != Vector2i(11, 8) and cell != Vector2i(11, 9) and not rocks.has(cell):
				rocks.append(cell)
	for seat: int in [1, 2]:
		var world: World = PocketRig.world(rocks)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = PocketRig.economy(world, seat)
		(
			assert_bool(economy._cuts_exit(view, plant, PocketRig.at(seat, Vector2i(11, 8), TWO)))
			. is_true()
		)
		assert_int(economy._exit.fills).is_equal(0)
		assert_int(economy._exit.floods).is_equal(0)  # Refused outright: no walk is taken.


## A footprint on the map's edge: rock at (11, 0), (12, 1) and (13, 1) leaves a two-tile pocket on
## the top edge, (12, 0) and (13, 0); a plant at (14, 0) closes it on the squad standing there
## (lens 2: the smoke probe found units walled in at the edge). It passes with the guard off.
func test_a_plant_on_the_edge_that_walls_in_units_is_refused() -> void:
	var rocks: Array[Vector2i] = [Vector2i(11, 0), Vector2i(12, 1), Vector2i(13, 1)]
	for seat: int in [1, 2]:
		var world: World = PocketRig.world(rocks)
		PocketRig.unit(world, seat, "rifle_squad", Vector2i(12, 0))
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var site: Vector2i = PocketRig.at(seat, Vector2i(14, 0), TWO)
		assert_bool(PocketRig.economy(world, seat)._cuts_exit(view, plant, site)).is_true()
		assert_bool(PocketRig.economy(world, seat, 0)._cuts_exit(view, plant, site)).is_false()


## The cost on a dense base (lens 2 of #1220: the perf arenas run the frozen defs with the guard
## off, so CI never times the shipped cost): a plant tried on every tile of a 16 x 16 window round
## seat 1's base of a Headquarters, a barracks, a factory and four plants, with squads about. The
## counts are deterministic and pinned; a fill stops past the budget, so each costs at most 200
## cells, and floods (full-map walks) stay rare.
func test_a_dense_base_costs_few_floods() -> void:
	var world: World = PocketRig.world()
	AiRig.give(world, 1, "barracks", 12, 3)
	AiRig.give(world, 1, "vehicle_factory", 12, 6)
	for plant_at: Vector2i in [Vector2i(5, 8), Vector2i(5, 10), Vector2i(8, 12), Vector2i(10, 12)]:
		AiRig.give(world, 1, "power_plant", plant_at.x, plant_at.y)
	for squad_at: Vector2i in [Vector2i(1, 1), Vector2i(14, 10), Vector2i(7, 6)]:
		PocketRig.unit(world, 1, "rifle_squad", squad_at)
	var plant: int = AiRig.type_of(world, "power_plant")
	var view: PlayerView = PlayerView.of(world, 1)
	var economy: AiEconomy = PocketRig.economy(world, 1)
	var refused: int = 0
	for y: int in 16:
		for x: int in 16:
			economy._exit.skips = 0
			refused += int(economy._cuts_exit(view, plant, Vector2i(x, y)))
	assert_int(economy._exit.bases_made).is_equal(1)
	assert_int(economy._exit.floods).is_equal(50)  # The corridor check, per class.
	assert_int(economy._exit.fills).is_equal(123)  # Bounded: at most 200 cells each.
	assert_int(refused).is_equal(19)


## The pocket guard alone (`exit_guard_producers` 0) still checks a new producer's own spawn cell:
## a barracks into the pocket whose gap is rock is refused.
func test_the_pocket_guard_alone_checks_a_new_producer() -> void:
	var gap: Array[Vector2i] = [Vector2i(4, 1), Vector2i(4, 2)]
	for seat: int in [1, 2]:
		var world: World = PocketRig.world(gap)
		var barracks: int = AiRig.type_of(world, "barracks")
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = PocketRig.economy(world, seat)
		economy._exit.producers = false
		var corner: Vector2i = PocketRig.at(seat, Vector2i(0, 0), TWO)
		assert_bool(economy._cuts_exit(view, barracks, corner)).is_true()


## A closed region is a pocket when it holds, walking to the estimate before (`_far`), an own unit
## of the class, the Headquarters' ring or a guarded spawn cell, and is not the estimate's own.
func test_what_a_closed_region_holds() -> void:
	var guard: AiExitGuard = AiExitGuard.new()
	var far: PackedInt32Array = PackedInt32Array([10, 10, 10, -1, 10, 0, 10, 10, 10, 10])
	guard._far = [far]
	guard._away = PackedInt32Array([5])
	guard._home = PackedInt32Array([9])
	guard._exits = [PackedInt32Array([7])]
	guard._unit_at = {2: 1 << World.MoveClass.FOOT, 3: 1 << World.MoveClass.FOOT}
	var foot: int = World.MoveClass.FOOT
	assert_bool(guard._holds_guarded(PackedInt32Array([1, 2]), 0, foot)).is_true()
	assert_bool(guard._holds_guarded(PackedInt32Array([1, 2]), 0, foot + 1)).is_false()
	assert_bool(guard._holds_guarded(PackedInt32Array([2, 5]), 0, foot)).is_false()
	assert_bool(guard._holds_guarded(PackedInt32Array([3]), 0, foot)).is_false()
	assert_bool(guard._holds_guarded(PackedInt32Array([9]), 0, foot)).is_true()
	assert_bool(guard._holds_guarded(PackedInt32Array([7]), 0, foot)).is_true()
	assert_bool(guard._holds_guarded(PackedInt32Array([1, 4, 6]), 0, foot)).is_false()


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
