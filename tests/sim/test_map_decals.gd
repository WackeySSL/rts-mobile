extends GdUnitTestSuite
## `MapDef.decal_looks` / `decal_cells` (plan row P716w) are for the view only: a scenario with a
## decal and the same scenario without one load to the same map digest and `defs_hash`, and step to
## the same `state_hash`.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const TICKS: int = 20


func test_a_decal_moves_no_hash() -> void:
	var plain: ScenarioDef = _scenario(false)
	var decal: ScenarioDef = _scenario(true)
	var first: World = World.from_scenario(plain, DetRandom.create(1, DetRandom.STREAM_SIM))
	var second: World = World.from_scenario(decal, DetRandom.create(1, DetRandom.STREAM_SIM))
	assert_int(WorldHash.map_digest(second)).is_equal(WorldHash.map_digest(first))
	assert_int(WorldHash.defs_hash(second)).is_equal(WorldHash.defs_hash(first))
	for _tick: int in TICKS:
		Sim.step(first, [])
		Sim.step(second, [])
	assert_int(WorldHash.state_hash(second)).is_equal(WorldHash.state_hash(first))


func _scenario(with_decal: bool) -> ScenarioDef:
	var scenario: ScenarioDef = Rig.scenario()
	var map: MapDef = MapDef.new()
	var rows: PackedStringArray = PackedStringArray()
	for _row: int in 16:
		rows.append(".".repeat(16))
	map.rows = rows
	map.terrain = load("res://data/terrain/standard.tres") as TerrainSetDef
	if with_decal:
		map.decal_looks = [&"wreck"]
		map.decal_cells = [Vector2i(6, 9)]
	scenario.map = map
	return scenario
