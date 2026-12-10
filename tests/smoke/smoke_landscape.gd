extends RefCounted
## The generated map of a smoke match (P696, `--landscape`): `GeneratedMatch.scenario_for`, the
## path the skirmish takes, on a template scenario. smoke_run.gd loads it at run time, never by a
## preload: `GeneratedMatch` names the `DetRng` autoload, which an `-s` script's preloads compile
## before (`LANDSCAPE_SCRIPT`).


## `{scenario, map_spec}` of the map of landscape `type` and `size` whose seed is `map_seed_of`
## the match seed, on the template at `path`; empty when no map is made.
static func scenario_of(path: String, match_seed: int, type: String, size: int) -> Dictionary:
	var Smoke: GDScript = load("res://tests/smoke/smoke_run.gd")
	var spec: MapSpec = MapGen.spec_for(Smoke.map_seed_of(match_seed), StringName(type), size)
	var scenario: ScenarioDef = GeneratedMatch.scenario_for(load(path) as ScenarioDef, spec)
	if scenario == null:
		return {}
	return {
		"scenario": scenario,
		"map_spec": {"type": type, "map_seed": spec.map_seed, "size": spec.size},
	}
