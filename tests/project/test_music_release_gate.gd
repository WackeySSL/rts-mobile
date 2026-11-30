extends GdUnitTestSuite
## The music release gate (ADR 0058 section 8 check 6, plan row R1): the check script and its
## offline test exist, CI's required checks job runs the offline test, every release workflow runs
## the check before it exports, every manifest entry names a licence the check knows, and the Play
## checklist carries the step. A release workflow is one named `release*.yml` or one that names the
## `play-release` environment (ADR 0040: only Phase 7's `release.yml` does); until Phase 7 there is
## none, and the moment one lands without the check this suite fails.

const CHECK: String = "res://scripts/ci/check-music-licence.sh"
const CHECK_RUN: String = "bash scripts/ci/check-music-licence.sh"
const OFFLINE: String = "res://scripts/ci/test-check-music-licence.sh"
const OFFLINE_STEP: String = "      - name: Offline test of the music release gate"
const OFFLINE_RUN: String = "        run: bash scripts/ci/test-check-music-licence.sh"
const WORKFLOWS: String = "res://.github/workflows/"
const CHECKS_JOB: String = "  checks:"
const TESTS_JOB: String = "  tests:"
const MANIFEST: String = "res://tools/elevenmusic/manifest.json"
const CHECKLIST: String = "res://docs/store/play-console-checklist.md"
## The licences the check knows: blocked, then the two that clear a file.
const LICENCES: Array[String] = ["creator-dev", "company-use", "written-confirmation"]
## A line that exports a build for the store.
const EXPORT_MARKERS: Array[String] = ["export-android.sh", "--export-release"]


func test_the_check_and_its_offline_test_exist() -> void:
	for path: String in [CHECK, OFFLINE]:
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
	assert_str(FileAccess.get_file_as_string(CHECK)).contains("creator-dev")


func test_the_required_checks_job_runs_the_offline_test() -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string(WORKFLOWS + "ci.yml").split("\n")
	var step: int = lines.find(OFFLINE_STEP)
	assert_int(step).is_greater(lines.find(CHECKS_JOB))
	assert_int(step).is_less(lines.find(TESTS_JOB))
	assert_str(lines[step + 1]).is_equal(OFFLINE_RUN)
	assert_str(lines[step + 2].strip_edges()).is_empty()


func test_every_release_workflow_runs_the_check_before_it_exports() -> void:
	var releases: int = 0
	for file_name: String in DirAccess.get_files_at(WORKFLOWS):
		if not file_name.ends_with(".yml"):
			continue
		var text: String = FileAccess.get_file_as_string(WORKFLOWS + file_name)
		if not (file_name.begins_with("release") or text.contains("play-release")):
			continue
		releases += 1
		var at: int = text.find(CHECK_RUN)
		assert_int(at).override_failure_message(file_name + " has no music gate").is_greater(-1)
		for marker: String in EXPORT_MARKERS:
			var export_at: int = text.find(marker)
			if export_at > -1:
				assert_int(at).override_failure_message(file_name + ": gate after export").is_less(
					export_at
				)
	# None before Phase 7 (ADR 0040); the count is here so a reader sees it is the guard that waits.
	assert_int(releases).is_greater_equal(0)


func test_every_manifest_entry_names_a_licence_the_check_knows() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	assert_bool(data is Dictionary).is_true()
	var files: Array = (data as Dictionary).get("files", [])
	assert_int(files.size()).is_greater(0)
	for entry: Variant in files:
		var licence: String = str((entry as Dictionary).get("music_licence", ""))
		assert_array(LICENCES).override_failure_message(str(entry)).contains([licence])


func test_the_play_checklist_carries_the_gate() -> void:
	var text: String = FileAccess.get_file_as_string(CHECKLIST)
	assert_str(text).contains("**M12** Music release gate")
	assert_str(text).contains(CHECK_RUN)
	for licence: String in LICENCES.slice(1):  # The two that clear a file.
		assert_str(text).contains("`%s`" % licence)
