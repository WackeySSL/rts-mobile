class_name MapGen
extends RefCounted
## The map generator's entry (ADR 0055 section 12), core only: noise, blob mask and the symmetric
## writer. P693b adds landforms and heights, P694 features and validation. A pure static module,
## called once on the main thread before `World.from_scenario`, never inside the tick.

## Moves with every change to the output: the generator code and the preset data together (the
## digest test in tests/sim/mapgen pins both). An app generates only its own version.
const VERSION: int = 1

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
	## Cell visits charged, a pure function of the spec.
	var visits: int = 0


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


## Generates the core grids for `spec` from `rng`, the `DetRng` stream `STREAM_MAPGEN` made from
## the map seed outside game/sim. The noise is drawn whole and its canonical half mirrored, so
## everything after it is symmetric by construction.
static func generate(spec: MapSpec, preset: MapGenPresetDef, rng: DetRandom) -> Result:
	var result: Result = Result.new()
	if not problems(spec, preset).is_empty():
		return result
	var size: int = spec.size
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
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
	result.visits = budget.visits
	result.ok = not budget.exceeded
	return result
