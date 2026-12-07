class_name PerfRelief
extends RefCounted
## The perf card's relief numbers (plan P692, ADR 0055 sections 11 and 15), report only: how many
## relief sprites the map draws (`WallLayer`'s pieces: tops, cliff faces, crests and ramps, plus its
## props: trees and houses) and `mapgen_ms`, the wall time of one generation on this device. The
## generation is the medium landscape at the largest size from a fixed seed, so every phone and CI
## times the same map; the target on the reference phone is at most 150 ms typical and 400 ms
## worst (ADR 0055 section 11), printed beside it with no verdict. The arena runs it once while it
## loads, before the card's preflight, so its long frame lies in no timed window.

## The map timed: landscape type, size and seed (dev settings of the measurement, no rule value).
const MAPGEN_TYPE: StringName = &"map_2"
const MAPGEN_SIZE: int = 64
const MAPGEN_SEED: int = 692
const TERRAIN_PATH: String = GeneratedMatch.TERRAIN_PATH
const MAPGEN_TYPICAL_MS: float = 150.0
const MAPGEN_WORST_MS: float = 400.0
## The figures of every recorded frame, not of the heavy window (which a relief arena with few
## rigs never reaches): draw calls, the main thread's process time and the render CPU, p95.
const LINE: String = (
	"relief | fps %.1f | frame p95 %.1f ms | all frames p95: draw calls %d, view %.2f ms, render "
	+ "CPU %.2f ms | relief sprites %d (props %d) | mapgen_ms %.1f (%s %d, %d attempts; target "
	+ "%.0f typical, %.0f worst) (no verdict)"
)


## One generation of the timed map: `ms` (wall time), `attempts` and `ok`. A missing preset gives
## `ok` false and 0 ms.
static func time_mapgen() -> Dictionary:
	var out: Dictionary = {"ms": 0.0, "attempts": 0, "ok": false}
	var preset: MapGenPresetDef = GeneratedMatch.preset_of(MAPGEN_TYPE)
	if preset == null:
		return out
	var spec: MapSpec = MapGen.spec_for(MAPGEN_SEED, MAPGEN_TYPE, MAPGEN_SIZE)
	var terrain: TerrainSetDef = load(TERRAIN_PATH) as TerrainSetDef
	var rng: DetRandom = DetRng.create(spec.map_seed, DetRandom.STREAM_MAPGEN)
	var start: int = Time.get_ticks_usec()
	var made: MapGen.Result = MapGen.generate(spec, preset, rng, terrain)
	out["ms"] = (Time.get_ticks_usec() - start) / 1000.0
	out["attempts"] = made.attempts
	out["ok"] = made.ok
	return out


## The relief sprites `walls` made in its last build: pieces and props (0 for none or a flat map).
static func sprites(walls: WallLayer) -> int:
	return walls.piece_count() + walls.prop_count() if walls != null else 0


## The card's relief line over a summary (`PerfHud.summary`).
static func line(s: Dictionary) -> String:
	return (
		LINE
		% [
			s["fps_avg"],
			s["frame_p95_ms"],
			s["draw_calls_all_p95"],
			s["view_all_p95_ms"],
			s["render_cpu_all_p95_ms"],
			s["relief_sprites"],
			s["relief_props"],
			s["mapgen_ms"],
			MAPGEN_TYPE,
			MAPGEN_SIZE,
			s["mapgen_attempts"],
			MAPGEN_TYPICAL_MS,
			MAPGEN_WORST_MS,
		]
	)
