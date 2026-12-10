class_name MapGen
extends RefCounted
## The map generator's entry (ADR 0055 section 12): noise, blob mask, the symmetric writer, the
## landforms, the ramps (P693b, P693c) and the outlines (P694c). P694 adds features and
## validation. A pure static module, called once on the main thread before `World.from_scenario`,
## never inside the tick.

## Moves with every change to the output: the generator code and the preset data together (the
## digest test in tests/sim/mapgen pins both). An app generates only its own version.
const VERSION: int = 13

const REFUSE_VERSION: String = "made with another version of the game"


## What `generate` returns. `ok` is false when the spec was refused or the budget ran out.
class Result:
	extends RefCounted
	var ok: bool = false
	var cols: int = 0
	var rows: int = 0
	## The symmetric noise field (0..1000) and the blob mask built from it (0 or 1).
	var field: PackedInt32Array = PackedInt32Array()
	var mask: PackedByteArray = PackedByteArray()
	## The authored levels (`MapRelief.LOW`, `RAMP`, `HIGH`; the cliffs are derived at load) and the
	## water mask (1 on a LOW cell), one byte per cell.
	var levels: PackedByteArray = PackedByteArray()
	var water: PackedByteArray = PackedByteArray()
	## The ramps placed in the canonical half, `MapRamps.LOG_STRIDE` ints each: shape, class, width.
	var ramp_log: PackedInt32Array = PackedInt32Array()
	## The cells the ramps' frames keep (1), which the outline pass leaves as they are (P694c), and
	## the outline defects it could not fix (a look defect, never a refusal).
	var kept: PackedByteArray = PackedByteArray()
	var outline_misses: int = 0
	## What the pass itself could not fix (water and raised ground, `MapOutline.misses`).
	var pass_misses: int = 0
	## Rock pocket growth (follow-up b): cells of rock added, and the woods cells among them.
	var grown: int = 0
	var grown_woods: int = 0
	## Writes `repair_pockets` made (rock to water, grown blobs): none means a second pocket fill
	## has nothing to find.
	var repairs: int = 0
	## True once `MapCheck.run` has repaired and grown the pockets (B13): a second run on the same
	## result only checks, so `MapCheck.run` is idempotent.
	var repaired: bool = false
	## Cell visits charged, a pure function of the spec.
	var visits: int = 0
	## The features (P694): the ground symbol of each cell (ASCII of the standard terrain), the ore
	## kind of each ore cell (1 oil, 2 gas), the two start tiles, the rows a crossing used (the
	## canonical half and its mirror), the attempts made, whether the fallback recipe was built, and
	## the problems the last failed check found.
	var ground: PackedByteArray = PackedByteArray()
	var ore_kind: PackedByteArray = PackedByteArray()
	var starts: PackedInt32Array = PackedInt32Array()
	var crossings: PackedInt32Array = PackedInt32Array()
	var attempts: int = 0
	var fallback: bool = false
	var problems: PackedStringArray = PackedStringArray()


## A spec of this app's version.
static func spec_for(map_seed: int, type: StringName, size: int) -> MapSpec:
	return MapSpec.make(VERSION, map_seed, type, size)


## One text per reason the spec cannot be generated with `preset`, empty when it can. Another
## version is refused, never converted (ADR 0055 question 11). Load time (`# alloc-ok`).
static func problems(spec: MapSpec, preset: MapGenPresetDef) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if spec.version != VERSION:
		out.append(REFUSE_VERSION)
	if spec.type != preset.id:
		out.append("landscape type %s is not the preset's %s" % [spec.type, preset.id])  # alloc-ok
	if not preset.sizes.has(spec.size):
		out.append("size %d is not one of the preset's sizes" % spec.size)  # alloc-ok
	if spec.players != 2:
		out.append("only two players are supported")
	return out


## Generates the map for `spec` from `rng`, the `DetRng` stream `STREAM_MAPGEN` made from the map
## seed outside game/sim. With a terrain set it makes the features and checks them (`MapCheck`);
## a failed attempt is rolled again from the same stream, up to `attempts_max`; then, or as soon
## as the attempts' shared visit budget runs out, the fallback recipe is built (ADR 0055, P694).
## Without one it stops at the landforms (the core). The noise is drawn whole and its canonical
## half mirrored, so everything after it is symmetric by construction.
static func generate(
	spec: MapSpec,
	preset: MapGenPresetDef,
	rng: DetRandom,
	terrain: TerrainSetDef = null,
	rules: RulesDef = null
) -> Result:
	var result: Result = Result.new()
	if not problems(spec, preset).is_empty():
		return result
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	if terrain == null:
		return _landforms(spec, preset, rng, budget)
	var attempts: int = 0
	while attempts < preset.attempts_max and not budget.exceeded:
		result = _landforms(spec, preset, rng, budget)
		if result.ok:
			MapFeatures.apply(result, preset, rng, terrain, budget, MapCheck.gap_of(rules))
			result.problems = MapCheck.run(result, preset, terrain, rules, budget)
			_count_misses(result, preset, budget)
			result.ok = result.problems.is_empty() and not budget.exceeded
		result.visits = budget.visits
		attempts += 1
		result.attempts = attempts
		if result.ok:
			return result
	return _fallback(spec, preset, rng, terrain, rules, attempts)


## The fallback recipe: flat dry ground with the starts, the ore, woods and hamlets.
## It has no relief and no water for a crossing to span, so the only checks it can fail are its own
## features'. It runs on a budget of its own, whatever the attempts spent. Ore is placed after the
## woods and hamlets (B11b), so they no longer push a safe field past its distance; when the checks
## still fail (a tree or a house walls a cell into ring 1), it is built again bare, with the starts
## and the ore only, so the generator never returns no map: a stopgap, now rare. `attempts` is
## how many were made before it (`attempts_max`, or fewer when the budget ran out).
static func _fallback(
	spec: MapSpec,
	preset: MapGenPresetDef,
	rng: DetRandom,
	terrain: TerrainSetDef,
	rules: RulesDef,
	attempts: int = -1
) -> Result:
	var result: Result = _flat(spec, preset, rng, terrain, rules)
	if not result.ok:
		# Woods or a house can wall a cell into ring 1: build it again bare (starts and ore only).
		var bare: MapGenPresetDef = preset.duplicate()  # alloc-ok: a failed fallback, rare
		bare.wood_clusters = 0
		bare.hamlet_count = 0
		result = _flat(spec, bare, rng, terrain, rules)
	result.attempts = preset.attempts_max if attempts < 0 else attempts
	result.fallback = true
	return result


## One build of the fallback recipe on a budget of its own.
static func _flat(
	spec: MapSpec, preset: MapGenPresetDef, rng: DetRandom, terrain: TerrainSetDef, rules: RulesDef
) -> Result:
	var result: Result = Result.new()
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	result.cols = spec.size
	result.rows = spec.size
	result.levels.resize(spec.size * spec.size)
	result.water.resize(spec.size * spec.size)
	result.mask.resize(spec.size * spec.size)
	MapFeatures.apply(result, preset, rng, terrain, budget, MapCheck.gap_of(rules))
	result.problems = MapCheck.run(result, preset, terrain, rules, budget)
	_count_misses(result, preset, budget)
	result.ok = result.problems.is_empty()
	result.visits = budget.visits
	return result


## The ground edge count of a map that passed its checks, once (an attempt that fails is re-rolled).
static func _count_misses(result: Result, preset: MapGenPresetDef, budget: MapBudget) -> void:
	if result.problems.is_empty() and preset.outline != null:
		result.outline_misses = MapPockets.count_misses(result, budget)


## The landforms of one attempt: noise, blob mask, plateaus, water, ramps and outlines.
static func _landforms(
	spec: MapSpec, preset: MapGenPresetDef, rng: DetRandom, budget: MapBudget
) -> Result:
	var result: Result = Result.new()
	var size: int = spec.size
	result.cols = size
	result.rows = size
	result.field = MapNoise.value_field(rng, size, size, preset.noise_step, budget)
	if result.field.is_empty():
		return result
	if not budget.charge(size * size):
		return result
	MapSym.mirror_ints(result.field, size, size, preset.symmetry)
	var mask: PackedByteArray = MapNoise.threshold(result.field, preset.threshold, budget)
	for _pass: int in preset.smooth_passes:
		mask = MapNoise.smooth(mask, size, size, budget)
	mask = MapNoise.open(mask, size, size, budget)
	mask = MapNoise.close(mask, size, size, budget)
	result.mask = mask
	var land: MapRamps = MapLandforms.build(preset, rng, result.field, mask, size, budget)
	var ramped: bool = not budget.exceeded and land.run()
	result.kept = land.kept()
	if ramped and preset.outline != null:
		var shape: MapOutline = MapOutline.make(
			preset, result.field, land.levels, land.water, result.kept, size, budget
		)
		shape.run()
		land.levels = shape.levels
		land.water = shape.water
		result.pass_misses = shape.misses
	result.levels = land.levels
	result.water = land.water
	result.ramp_log = land.ramp_log
	result.visits = budget.visits
	result.ok = ramped and not budget.exceeded
	return result
