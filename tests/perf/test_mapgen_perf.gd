extends GdUnitTestSuite
## The generator's report line (plan row P692, ADR 0055 section 11): the map the phone card times
## (`PerfRelief`: the medium landscape at its largest size from a fixed seed) is generated once
## more and the suite prints one line, `PERF mapgen type=map_2 size=64 mapgen_ms=... attempts=...
## visits=... ok=true`, which the job summary of ci.yml copies under its own heading. Report only:
## nothing gates on a time (the target on the reference phone is the card's). What is asserted is
## deterministic: a second generation from the same seed makes the same attempts and visits.

const HEAD: String = "PERF mapgen"


func test_the_timed_map_prints_its_line_and_generates_the_same_twice() -> void:
	var first: MapGen.Result = _generate()
	var start: int = Time.get_ticks_usec()
	var again: MapGen.Result = _generate()
	var usec: int = Time.get_ticks_usec() - start
	assert_bool(again.ok).is_true()
	assert_int(again.attempts).is_equal(first.attempts)
	assert_int(again.visits).is_equal(first.visits)
	var parts: PackedStringArray = PackedStringArray([HEAD])
	parts.append("type=%s" % PerfRelief.MAPGEN_TYPE)
	parts.append("size=%d" % PerfRelief.MAPGEN_SIZE)
	parts.append("seed=%d" % PerfRelief.MAPGEN_SEED)
	parts.append("mapgen_ms=%.1f" % (usec / 1000.0))
	parts.append("attempts=%d" % again.attempts)
	parts.append("visits=%d" % again.visits)
	parts.append("ok=%s" % again.ok)
	var text: String = " ".join(parts)
	print(text)
	assert_str(text).starts_with(HEAD + " type=")


func _generate() -> MapGen.Result:
	var preset: MapGenPresetDef = GeneratedMatch.preset_of(PerfRelief.MAPGEN_TYPE)
	var spec: MapSpec = MapGen.spec_for(
		PerfRelief.MAPGEN_SEED, PerfRelief.MAPGEN_TYPE, PerfRelief.MAPGEN_SIZE
	)
	var terrain: TerrainSetDef = load(PerfRelief.TERRAIN_PATH) as TerrainSetDef
	var rng: DetRandom = DetRandom.create(spec.map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen.generate(spec, preset, rng, terrain)
