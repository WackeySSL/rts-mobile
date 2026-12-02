extends GdUnitTestSuite
## P718: the Mission bots workflow plays every mission's bot in Actions, never in a session.
## Pins what a review can only see by eye:
##  - it runs on a PR or a push to main that touches the missions (data, mission sim, the bots' AI,
##    tests/missions, its own scripts) and by hand, with read-only contents and no other grant;
##  - every action is pinned by SHA, and it checks that the native sim played;
##  - the runner plays both implementations, every mission of the catalog, and a mission with no
##    bot is a run the report fails;
##  - the report's script tests (scripts/ci/test-mission-report.sh, ci.yml's checks job) pass; this
##    suite runs them too, so verify.sh covers them.

const WORKFLOW: String = "res://.github/workflows/missions.yml"
const RUNNER: String = "res://tests/missions/run_mission_bots.gd"
const PATHS: Array[String] = [
	"data/missions/**",
	"data/maps/mission_*",
	"data/scenarios/mission_*",
	"game/sim/Mission*.gd",
	"game/sim/Carry.gd",
	"game/ai/Tutorial*.gd",
	"tests/missions/**",
	"scripts/run-mission-bots.sh",
	"scripts/ci/mission-report.py",
	".github/workflows/missions.yml",
]


func test_it_runs_on_mission_changes_and_by_hand_with_read_only_contents() -> void:
	var text: String = FileAccess.get_file_as_string(WORKFLOW)
	for event: String in [
		"  pull_request:\n", "  push:\n    branches: [main]\n", "  workflow_dispatch:\n"
	]:
		assert_bool(text.contains(event)).override_failure_message(event).is_true()
	assert_bool(text.contains("schedule:")).is_false()
	for path: String in PATHS:
		# Once for pull_request and once for push.
		assert_int(text.count('      - "%s"\n' % path)).override_failure_message(path).is_equal(2)
	assert_bool(text.contains("permissions: {}\n")).is_true()
	assert_bool(text.contains("    permissions:\n      contents: read\n    steps:")).is_true()
	for grant: String in ["write", "id-token"]:
		assert_bool(text.contains(grant)).override_failure_message(grant).is_false()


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
	assert_bool(text.contains("bash scripts/run-mission-bots.sh --seeds")).is_true()
	(
		assert_bool(text.contains("""grep -q '"impl": "native"' build/missions/report.json"""))
		. is_true()
	)
	assert_bool(text.contains("python3 -I scripts/ci/mission-report.py")).is_true()


func test_the_runner_plays_both_sims_every_mission_and_reports_a_missing_bot() -> void:
	var text: String = FileAccess.get_file_as_string(RUNNER)
	assert_bool(text.contains("MissionCatalog.load_default().chapters")).is_true()
	assert_bool(text.contains("impls.append(Impls.Impl.NATIVE)")).is_true()
	assert_bool(text.contains('"end": "no bot"')).is_true()
	assert_bool(text.contains("extends SceneTree")).is_true()  # Not a suite: run-tests.sh skips it.


func test_the_offline_mission_report_test_passes() -> void:
	var output: Array = []
	var path: String = ProjectSettings.globalize_path("res://scripts/ci/test-mission-report.sh")
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
