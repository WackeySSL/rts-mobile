extends GdUnitTestSuite
## The harvest tap by kind (plan row P813, ADR 0061 section 5): with mixed kinds a tanker takes only
## the cells of its own `type_harvest_kind` (the sim's rule, `Harvest._scan` from P812), so
## `OrderRules.ore_within` counts only the cells of the selected tankers' kinds
## (`OrderRules.harvest_kinds`), and a tap on the other kind's ore alone is a MOVE. `near_field`
## stays the field test for every kind, so a tap in the middle of the other kind's cell still
## harvests the tankers' own kind within the pick. A mirror match
## (`ore_mixed` 0) or a snapshot without the kind tables counts every cell, as before. P812's kind
## test in `_scan` is not on this row's base (P811), so the agreement case checks the input against
## the sim's kind data itself (`World.ore_kind`, `type_harvest_kind`) on a real cross match.

const Rig: GDScript = preload("res://tests/input/support/orders_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const CROSS_SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const RULES_PATH: String = "res://data/rules.tres"
const FOSSIL_PATH: String = "res://data/factions/fossil.tres"
const FOSSIL: int = World.HarvestKind.FOSSIL
const LITHIUM: int = World.HarvestKind.LITHIUM
const FIELD_CELL: Vector2 = Vector2(0.0, 528.0)  ## The middle of the rig's tile (16, 16).

var _snap: MatchSnapshot
var _menu: bool = false  ## The scene case began MenuRig.
var _window_size_before: Vector2i


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


## Types: 0 a rifle, 1 a fossil tanker, 2 a lithium tanker. Ids 1 (rifle), 2 (fossil tanker),
## 3 (lithium tanker). Two ore cells on a map 8 tiles wide: index 0 = cell 10, tile (2, 1), lithium;
## index 1 = cell 11, tile (3, 1), fossil; both with ore.
func before_test() -> void:
	_snap = MatchSnapshot.new()
	_snap.type_harvest = PackedInt32Array([0, 500, 500])
	_snap.type_harvest_kind = PackedInt32Array([0, FOSSIL, LITHIUM])
	_snap.unit_id = PackedInt32Array([1, 2, 3])
	_snap.owner = PackedInt32Array([1, 1, 1])
	_snap.type_index = PackedInt32Array([0, 1, 2])
	_snap.map_cols = 8
	_snap.ore_cell = PackedInt32Array([10, 11])
	_snap.ore_amount = PackedInt32Array([5, 5])
	_snap.ore_kind = PackedByteArray([LITHIUM, FOSSIL])
	_snap.ore_mixed = 1


func after_test() -> void:
	if _menu:
		_menu = false
		MenuRig.end()
		UiScale.clear_override()
		CommandQueue.clear()


func test_the_kinds_are_the_selected_tankers_bits_and_any_without_mixed_kinds() -> void:
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array([2]))).is_equal(1 << FOSSIL)
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array([3]))).is_equal(1 << LITHIUM)
	var both: int = (1 << FOSSIL) | (1 << LITHIUM)
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array([1, 2, 3]))).is_equal(both)
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array([1, 99]))).is_equal(0)
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array())).is_equal(0)
	_snap.ore_mixed = 0  # A mirror match: every cell is the shared kind.
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array([3]))).is_equal(OrderRules.ANY_KIND)
	_snap.ore_mixed = 1
	_snap.type_harvest_kind = PackedInt32Array()  # A snapshot built before ADR 0061.
	assert_int(OrderRules.harvest_kinds(_snap, PackedInt32Array([3]))).is_equal(OrderRules.ANY_KIND)


## (2500, 1500) is the lithium cell's centre, the fossil cell's 1000 milli east.
func test_ore_within_counts_only_the_cells_of_the_kinds() -> void:
	var at: Vector2i = Vector2i(2500, 1500)
	assert_bool(OrderRules.ore_within(_snap, at, 0, 1 << LITHIUM)).is_true()
	assert_bool(OrderRules.ore_within(_snap, at, 0, 1 << FOSSIL)).is_false()
	assert_bool(OrderRules.ore_within(_snap, at, 999, 1 << FOSSIL)).is_false()
	assert_bool(OrderRules.ore_within(_snap, at, 1000, 1 << FOSSIL)).is_true()
	assert_bool(OrderRules.ore_within(_snap, at, 3000, 0)).is_false()  # No tanker, no kind.
	assert_bool(OrderRules.ore_within(_snap, at, 0)).is_true()  # ANY_KIND, the default.
	_snap.ore_amount = PackedInt32Array([5, 0])  # The fossil cell is dry: nothing for fossil.
	assert_bool(OrderRules.ore_within(_snap, at, 3000, 1 << FOSSIL)).is_false()
	assert_bool(OrderRules.ore_within(_snap, at, 3000, 1 << LITHIUM)).is_true()
	_snap.ore_kind = PackedByteArray([LITHIUM])  # A kind table shorter than the cells: they count.
	_snap.ore_amount = PackedInt32Array([5, 5])
	assert_bool(OrderRules.ore_within(_snap, Vector2i(3500, 1500), 0, 1 << LITHIUM)).is_true()


## The field test counts every kind: a finger on either kind's cell is on the field.
func test_near_field_is_the_field_for_every_kind() -> void:
	assert_bool(OrderRules.near_field(_snap, IsoProjection.cell_centre_px(2, 1), 0.0)).is_true()
	assert_bool(OrderRules.near_field(_snap, IsoProjection.cell_centre_px(3, 1), 0.0)).is_true()


## The real Kestrel Flats cross match: every tanker type's kinds give `ore_within` exactly the
## answer of the sim's kind data, a cell with ore of the type's `type_harvest_kind` within the pick
## (the box, then the circle, as `Harvest._scan`), at a point every 500 milli round every field.
## With the chequer each field's cell centres reach ore of both kinds within the pick.
@warning_ignore("integer_division")
func test_on_a_real_cross_match_the_input_agrees_with_the_sims_kind_data() -> void:
	var world: World = World.from_scenario(load(CROSS_SCENARIO) as ScenarioDef)
	assert_int(world.ore_mixed).is_equal(1)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var pick: int = world.harvest_pick_milli
	var tankers: Array[int] = []
	for type: int in world.type_harvest.size():
		if world.type_harvest[type] > 0:
			tankers.append(type)
	assert_bool(tankers.size() >= 2).is_true()
	var cols: int = world.map_cols
	var tile: int = World.MILLI_PER_TILE
	var checked: int = 0
	for type: int in tankers:
		var kind: int = world.type_harvest_kind[type]
		for cell: int in world.ore_cell:
			var cx: int = cell % cols * tile + World.TILE_CENTRE
			var cy: int = cell / cols * tile + World.TILE_CENTRE
			assert_bool(OrderRules.ore_within(snap, Vector2i(cx, cy), pick, 1 << kind)).is_true()
			for step_x: int in range(-2, 3):
				for step_y: int in range(-2, 3):
					var at: Vector2i = Vector2i(cx + step_x * 1500, cy + step_y * 1500)
					var want: bool = _sim_has(world, at, pick, kind)
					var got: bool = OrderRules.ore_within(snap, at, pick, 1 << kind)
					assert_bool(got).override_failure_message("%s %d" % [at, type]).is_equal(want)
					checked += 1
	assert_int(checked).is_greater(1000)


func test_a_mirror_match_counts_every_cell_for_any_tanker() -> void:
	var scenario: ScenarioDef = (load(CROSS_SCENARIO) as ScenarioDef).duplicate() as ScenarioDef
	var fossil: FactionDef = load(FOSSIL_PATH) as FactionDef
	var factions: Array[FactionDef] = [null, fossil, fossil]
	scenario.factions = factions
	var world: World = World.from_scenario(scenario)
	assert_int(world.ore_mixed).is_equal(0)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var ids: PackedInt32Array = PackedInt32Array()
	for row: int in world.unit_count():
		if world.type_harvest[world.type_index[row]] > 0:
			ids.append(world.unit_id[row])
	assert_int(OrderRules.harvest_kinds(snap, ids)).is_equal(OrderRules.ANY_KIND)


## The rig's real tap: its two tankers on a field whose kind is set to theirs harvest, on the other
## kind it is a move (the finger is on the field, `near_field`, but none of their ore is in reach).
func test_a_tap_on_the_other_kinds_ore_moves_and_on_its_own_harvests() -> void:
	MenuRig.begin()
	_menu = true
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	var rig: Rig = Rig.new()
	var scene: Node2D = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	(scene.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()
	add_child(scene)
	await await_idle_frame()
	rig.bind(scene)
	rig.reset()
	var world: World = rig.runner.world
	var own: int = world.type_harvest_kind[world.type_index[world.index_of(Rig.TANKER_A)]]
	world.ore_mixed = 1
	world.ore_kind.fill(1 - own)
	rig.runner.run_ticks(1)
	rig.controller.selection.set_ids(PackedInt32Array([Rig.TANKER_A, Rig.TANKER_B]))
	var snap: MatchSnapshot = rig.runner.snapshot
	var reach: float = UiScale.dp(rig.controller.settings.hit_radius_dp)
	assert_bool(OrderRules.near_field(snap, FIELD_CELL, reach)).is_true()
	rig.tap_world(FIELD_CELL)
	assert_array(rig.sent).has_size(1)
	assert_int(rig.sent[0].type).is_equal(Command.Type.MOVE)
	world.ore_kind.fill(own)
	rig.runner.run_ticks(1)
	rig.sent.clear()
	rig.tap_world(FIELD_CELL)
	assert_array(rig.sent).has_size(1)
	assert_int(rig.sent[0].type).is_equal(Command.Type.HARVEST)


## The sim's kind data: a cell of `kind` with ore whose centre is within `pick` of `at`.
@warning_ignore("integer_division")
func _sim_has(world: World, at: Vector2i, pick: int, kind: int) -> bool:
	var cols: int = world.map_cols
	for index: int in world.ore_cell.size():
		if world.ore_amount[index] <= 0 or world.ore_kind[index] != kind:
			continue
		var cell: int = world.ore_cell[index]
		var dx: int = cell % cols * World.MILLI_PER_TILE + World.TILE_CENTRE - at.x
		var dy: int = cell / cols * World.MILLI_PER_TILE + World.TILE_CENTRE - at.y
		if absi(dx) <= pick and absi(dy) <= pick and dx * dx + dy * dy <= pick * pick:
			return true
	return false
