extends GdUnitTestSuite
## P696 part b: the map generator quality sweep runs in Actions, never in a session. Pins what a
## review can only see by eye: it runs by hand and on a PR that touches the generator, its data,
## the terrain kit or its own files (never a push or a schedule, not a required check), with
## read-only contents, one job per landscape type (the runner's TYPES), dispatch inputs seeds 200
## and sizes 48,56,64, every action pinned by SHA, and no gate on a fallback count. The report's
## script tests (scripts/ci/test-mapgen-quality-report.sh, ci.yml's checks job) run here too.

const WORKFLOW: String = "res://.github/workflows/mapgen-quality.yml"
const CI: String = "res://.github/workflows/ci.yml"
const RUNNER: GDScript = preload("res://tests/sim/mapgen/run_mapgen_quality.gd")
const PATHS: Array[String] = [
	"game/sim/mapgen/**",
	"data/mapgen/**",
	"assets/art/terrain/kit.tres",
	"game/view/TerrainKit*.gd",
	"game/view/RampKit.gd",
	"game/view/PropKit.gd",
	"game/view/Relief.gd",
	"game/sim/MapRelief.gd",
	"data/terrain/standard.tres",
	"data/rules.tres",
	"tests/sim/mapgen/run_mapgen_quality.gd",
	"tests/sim/mapgen/support/kit_fallbacks.gd",
	"scripts/run-mapgen-quality.sh",
	"scripts/ci/mapgen-quality-report.py",
	".github/workflows/mapgen-quality.yml",
]


func test_it_runs_by_hand_and_on_generator_or_kit_changes_only() -> void:
	var text: String = FileAccess.get_file_as_string(WORKFLOW)
	assert_bool(text.contains("  pull_request:\n")).is_true()
	assert_bool(text.contains("  workflow_dispatch:\n")).is_true()
	for absent: String in ["  push:", "schedule:"]:
		assert_bool(text.contains(absent)).override_failure_message(absent).is_false()
	for path: String in PATHS:
		assert_int(text.count('      - "%s"\n' % path)).override_failure_message(path).is_equal(1)
	assert_bool(text.contains("permissions: {}\n")).is_true()
	assert_bool(text.contains("    permissions:\n      contents: read\n")).is_true()
	for grant: String in ["write", "id-token"]:
		assert_bool(text.contains(grant)).override_failure_message(grant).is_false()
	assert_bool(text.contains("    timeout-minutes: 45\n")).is_true()


func test_the_dispatch_inputs_and_their_defaults() -> void:
	var text: String = FileAccess.get_file_as_string(WORKFLOW)
	var seeds: String = '      seeds:\n        description: "Seeds 1..N per type and size'
	seeds += ' (1 to 1000)"\n'
	seeds += '        type: string\n        default: "200"\n'
	assert_bool(text.contains(seeds)).is_true()
	assert_bool(text.contains('        type: string\n        default: "48,56,64"\n')).is_true()
	assert_bool(text.contains("SEEDS: ${{ inputs.seeds || '200' }}")).is_true()
	assert_bool(text.contains("SIZES: ${{ inputs.sizes || '48,56,64' }}")).is_true()
	assert_int(RUNNER.SEEDS).is_equal(200)
	assert_array(RUNNER.SIZES).is_equal([48, 56, 64])


func test_one_job_per_type_of_the_runner_and_the_runner_is_no_suite() -> void:
	var text: String = FileAccess.get_file_as_string(WORKFLOW)
	assert_array(RUNNER.TYPES).is_equal(["kestrel_flats", "map_2", "map_3"])
	assert_bool(text.contains("        type: [%s]\n" % ", ".join(RUNNER.TYPES))).is_true()
	for type: String in RUNNER.TYPES:
		(
			assert_bool(GeneratedMatch.preset_of(StringName(type)) != null)
			. override_failure_message(type)
			. is_true()
		)
	var source: String = (RUNNER as Script).source_code
	# Not a suite: run-tests.sh skips it.
	assert_bool(source.contains("extends SceneTree\n")).is_true()


func test_every_action_is_pinned_and_nothing_gates_on_a_fallback_count() -> void:
	var text: String = FileAccess.get_file_as_string(WORKFLOW)
	var pin: RegEx = RegEx.create_from_string("uses: [\\w./-]+@[0-9a-f]{40} # v\\d+\\.\\d+\\.\\d+$")
	var uses: int = 0
	for line: String in text.split("\n"):
		if line.contains("uses:"):
			uses += 1
			(
				assert_bool(pin.search(line.strip_edges()) != null)
				. override_failure_message(line)
				. is_true()
			)
	assert_int(uses).is_greater_equal(3)
	assert_bool(text.contains("bash scripts/run-mapgen-quality.sh --types")).is_true()
	assert_bool(text.contains("python3 -I scripts/ci/mapgen-quality-report.py")).is_true()
	assert_bool(text.contains('>> "$GITHUB_STEP_SUMMARY"')).is_true()
	assert_bool(text.contains("actions/upload-artifact@")).is_true()
	# The verdict is the report's exit code; no step reads a fallback count or tolerates failure.
	for gate: String in ["continue-on-error", "fallback", "jq "]:
		var lines: Array[String] = []
		for line: String in text.split("\n"):
			var plain: String = line.strip_edges()
			if line.contains(gate) and not plain.begins_with("#") and not plain.begins_with('- "'):
				lines.append(line)
		(
			assert_array(lines)
			. override_failure_message("a step mentions '%s': %s" % [gate, lines])
			. is_empty()
		)


func test_the_offline_report_test_passes_and_ci_runs_it() -> void:
	var output: Array = []
	var path: String = ProjectSettings.globalize_path(
		"res://scripts/ci/test-mapgen-quality-report.sh"
	)
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
	(
		assert_bool(
			FileAccess.get_file_as_string(CI).contains(
				"bash scripts/ci/test-mapgen-quality-report.sh"
			)
		)
		. is_true()
	)
