extends GdUnitTestSuite
## P697: the AI on generated maps workflow plays the landscape types in Actions, never in a session.
## Pins what a review can only see by eye:
##  - it runs by hand and on a PR that touches the AI, the generator, their data or its own files,
##    never on a push or a schedule (not a required check), with read-only contents and no other
##    grant, one job per landscape type plus the authored control (13500 ticks), each capped at 45
##    minutes; its verdict is report-only until the fix row P697b;
##  - every action is pinned by SHA, and it checks that the native sim played;
##  - the runner's types are the matrix's, it is no suite, and the rules count refusals apart;
##  - the report's script tests (scripts/ci/test-ai-generated-report.sh, ci.yml's checks job) pass;
##    this suite runs them too, so verify.sh covers them.

const WORKFLOW: String = "res://.github/workflows/ai-maps.yml"
const CI: String = "res://.github/workflows/ci.yml"
const RUNNER: GDScript = preload("res://tests/ai/run_generated_ai.gd")
const PATHS: Array[String] = [
	"game/ai/**",
	"game/sim/mapgen/**",
	"data/ai/**",
	"data/mapgen/**",
	"tests/ai/run_generated_ai.gd",
	"tests/ai/run_generated_ai.tscn",
	"tests/ai/support/generated_ai_rules.gd",
	"scripts/run-ai-generated.sh",
	"scripts/ci/ai-generated-report.py",
	".github/workflows/ai-maps.yml",
]


func test_it_runs_by_hand_and_on_ai_or_generator_changes_only() -> void:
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
	var matrix: Array[String] = RUNNER.TYPES.duplicate()
	matrix.append(RUNNER.CONTROL)
	assert_bool(text.contains("        type: [%s]\n" % ", ".join(matrix))).is_true()
	assert_bool(text.contains('          - type: authored\n            ticks: "13500"\n')).is_true()
	# A dispatch may lengthen the generated matches only; the control keeps its 13500.
	assert_bool(text.contains('if [ -n "$TICKS_IN" ] && [ "$TYPE" != authored ]; then')).is_true()
	assert_bool(text.contains("TICKS: ${{ steps.inputs.outputs.ticks }}")).is_true()


## Report-only until the fix row P697b: continue-on-error on the report step and nowhere else, and
## the table still goes to the step summary and the artifact.
func test_only_the_report_step_is_report_only() -> void:
	var text: String = FileAccess.get_file_as_string(WORKFLOW)
	assert_int(text.count("continue-on-error: true")).is_equal(1)
	(
		assert_bool(
			text.contains(
				"      - name: Report (ai-generated-report.py)\n        continue-on-error: true\n"
			)
		)
		. is_true()
	)
	assert_bool(text.contains("P697b")).is_true()
	assert_bool(text.contains('>> "$GITHUB_STEP_SUMMARY"')).is_true()
	assert_bool(text.contains("actions/upload-artifact@")).is_true()


func test_every_action_is_pinned_by_sha_and_the_native_sim_must_play() -> void:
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
	assert_int(uses).is_greater_equal(4)
	assert_bool(text.contains("bash scripts/run-ai-generated.sh --types")).is_true()
	assert_bool(text.contains("""grep -q '"impl": "native"'""")).is_true()
	assert_bool(text.contains("python3 -I scripts/ci/ai-generated-report.py")).is_true()


func test_the_runner_is_no_suite_and_plays_normal_against_normal_for_9000_ticks() -> void:
	assert_array(RUNNER.TYPES).is_equal(["kestrel_flats", "map_2", "map_3"])
	for type: String in RUNNER.TYPES:
		(
			assert_bool(GeneratedMatch.preset_of(StringName(type)) != null)
			. override_failure_message(type)
			. is_true()
		)
	assert_int(RUNNER.SEEDS).is_equal(30)
	assert_int(RUNNER.TICKS).is_equal(9000)
	assert_str(RUNNER.CONTROL).is_equal("authored")
	assert_array(RUNNER.LEVELS).is_equal(["normal", "normal"])
	var text: String = (RUNNER as Script).source_code
	assert_bool(text.contains("extends Node\n")).is_true()  # Not a suite: run-tests.sh skips it.
	assert_bool(text.contains("GeneratedMatch.scenario_for(")).is_true()


func test_the_offline_report_test_passes_and_ci_runs_it() -> void:
	var output: Array = []
	var path: String = ProjectSettings.globalize_path(
		"res://scripts/ci/test-ai-generated-report.sh"
	)
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
	(
		assert_bool(
			FileAccess.get_file_as_string(CI).contains(
				"bash scripts/ci/test-ai-generated-report.sh"
			)
		)
		. is_true()
	)
