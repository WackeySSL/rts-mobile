extends GdUnitTestSuite
## The ad release guard (plan row ADS1, modelled on R1's music gate): the check script and its
## offline test exist, CI's checks job runs the offline test, every release workflow runs the check
## with `--channel release` before it exports, and no workflow that builds the internal or the CI
## bundle runs it on the release channel (those keep Google's test units and FakeBilling). A release
## workflow is one named `release*.yml` or one that names the `play-release` environment (ADR 0040:
## only Phase 7's `release.yml` does); until Phase 7 there is none, and the moment one lands without
## the check this suite fails.

const CHECK: String = "res://scripts/ci/check-ad-release.sh"
const CHECK_RUN: String = "bash scripts/ci/check-ad-release.sh --channel release"
const OFFLINE: String = "res://scripts/ci/test-check-ad-release.sh"
const OFFLINE_STEP: String = "      - name: Offline test of the ad release guard"
const OFFLINE_RUN: String = "        run: bash scripts/ci/test-check-ad-release.sh"
const WORKFLOWS: String = "res://.github/workflows/"
const EXPORT_MARKERS: Array[String] = ["export-android.sh", "--export-release"]


func test_the_check_and_its_offline_test_exist() -> void:
	for path: String in [CHECK, OFFLINE]:
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
	var text: String = FileAccess.get_file_as_string(CHECK)
	assert_str(text).contains("FakeBilling")
	assert_str(text).contains("TEST_")


func test_the_checks_job_runs_the_offline_test() -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string(WORKFLOWS + "ci.yml").split("\n")
	var step: int = lines.find(OFFLINE_STEP)
	assert_int(step).is_greater(lines.find("  checks:"))
	assert_int(step).is_less(lines.find("  tests:"))
	assert_str(lines[step + 1]).is_equal(OFFLINE_RUN)


func test_every_release_workflow_runs_the_check_before_it_exports() -> void:
	for file_name: String in DirAccess.get_files_at(WORKFLOWS):
		if not file_name.ends_with(".yml"):
			continue
		var text: String = FileAccess.get_file_as_string(WORKFLOWS + file_name)
		if not (file_name.begins_with("release") or text.contains("play-release")):
			continue
		var at: int = text.find(CHECK_RUN)
		assert_int(at).override_failure_message(file_name + " has no ad guard").is_greater(-1)
		for marker: String in EXPORT_MARKERS:
			var export_at: int = text.find(marker)
			if export_at > -1:
				assert_int(at).override_failure_message(file_name + ": guard after export").is_less(
					export_at
				)


func test_the_ci_and_internal_workflows_never_run_the_release_channel() -> void:
	for file_name: String in DirAccess.get_files_at(WORKFLOWS):
		if not file_name.ends_with(".yml"):
			continue
		var text: String = FileAccess.get_file_as_string(WORKFLOWS + file_name)
		if file_name.begins_with("release") or text.contains("play-release"):
			continue
		assert_bool(text.contains(CHECK_RUN)).override_failure_message(file_name).is_false()
