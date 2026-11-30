extends GdUnitTestSuite
## Follow-up #87: the required check "verify" of ci.yml is a gate over the "checks" job and the four
## shards of the "tests" job. Pins what a review can only see by eye: the gate's needs and its
## verdict, the matrix, and the two places where the split of the suite files is checked.

const WORKFLOW: String = "res://.github/workflows/ci.yml"
const CHECKS_JOB: String = "  checks:"
const TESTS_JOB: String = "  tests:"
const GATE_JOB: String = "  verify:"
const SHARD_VERIFY_STEP: String = "Verify (native build, import, this shard's suites, error scan)"
const SHARD_TEST_STEP: String = "Offline test of the test sharding"
const SHARD_COVER_STEP: String = "Check that the shards cover every suite file once"


## "verify", the required check, gates on the checks job and every tests shard, and the Android
## jobs keep needing it alone. A red or skipped needed job turns it red; a cancelled run skips it.
func test_verify_is_a_gate_over_the_checks_job_and_the_four_test_shards() -> void:
	var lines: PackedStringArray = _lines()
	var gate: PackedStringArray = _job(lines, GATE_JOB)
	assert_array(Array(gate)).contains(
		[
			"    needs: [changes, checks, tests]",
			"    if: ${{ !cancelled() }}",
			"    runs-on: ubuntu-24.04"
		]
	)
	var text: String = "\n".join(gate)
	assert_bool(text.contains("CHECKS: ${{ needs.checks.result }}")).is_true()
	assert_bool(text.contains("TESTS: ${{ needs.tests.result }}")).is_true()
	assert_bool(text.contains('[ "$CHANGES" = "success" ] && [ "$CHECKS" = "success" ]')).is_true()
	# Skipped shards pass only for a docs-only run (CI1); any other non-success fails.
	(
		assert_bool(
			(
				text
				. contains(
					'[ "$TESTS" = "success" ] || { [ "$TESTS" = "skipped" ] && [ "$HEAVY" = "false" ]; }'
				)
			)
		)
		. is_true()
	)
	var tests: PackedStringArray = _job(lines, TESTS_JOB)
	assert_array(Array(tests)).contains(["        shard: [1, 2, 3, 4]", "      fail-fast: false"])
	assert_array(Array(tests)).contains(["    name: tests (shard ${{ matrix.shard }} of 4)"])
	for job_name: String in ["  android-debug-apk:", "  android-aab:", "  android-perf-apk:"]:
		assert_array(Array(_job(lines, job_name))).contains(["    needs: verify"])


## The split is checked twice, offline on a fixture and on this tree in the checks job, and in every
## shard before it runs; the matrix width is read from the job, never typed twice there.
func test_the_test_sharding_is_checked_in_the_checks_job_and_in_every_shard() -> void:
	var lines: PackedStringArray = _lines()
	var checks: PackedStringArray = _job(lines, CHECKS_JOB)
	_assert_step(
		checks,
		SHARD_TEST_STEP,
		[
			"run: |",
			"bash scripts/ci/test-shard-tests.sh",
			"python3 -I scripts/ci/shard-tests.py --check 4",
		]
	)
	var tests: PackedStringArray = _job(lines, TESTS_JOB)
	_assert_step(
		tests,
		SHARD_COVER_STEP,
		[
			"env:",
			"SHARDS: ${{ strategy.job-total }}",
			'run: python3 -I scripts/ci/shard-tests.py --check "$SHARDS"',
		]
	)
	var cover: int = tests.find("      - name: " + SHARD_COVER_STEP)
	assert_int(cover).is_greater(-1)
	assert_int(tests.find("      - name: " + SHARD_VERIFY_STEP)).is_greater(cover)
	assert_bool(FileAccess.file_exists("res://scripts/ci/shard-tests.py")).is_true()


## Every shard (not the checks job) has the pre-render post's Python pins once #699's requirements
## file exists, and the steps are skipped while it does not.
func test_every_shard_installs_the_prerender_python_pins_when_the_file_exists() -> void:
	var lines: PackedStringArray = _lines()
	var tests: String = "\n".join(_job(lines, TESTS_JOB))
	var checks: String = "\n".join(_job(lines, CHECKS_JOB))
	var guard: String = "      - if: hashFiles('tools/prerender/requirements.txt') != ''\n"
	var setup: String = (
		guard
		+ "        uses: actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0 # v7.1.0\n"
		+ "        with:\n"
		+ '          python-version: "3.13"\n'
	)
	var install: String = (
		guard
		+ "        name: Install the pre-render post's Python pins\n"
		+ "        run: python3 -m pip install -r tools/prerender/requirements.txt\n"
	)
	assert_bool(tests.contains(setup)).is_true()
	assert_bool(tests.contains(install)).is_true()
	assert_int(tests.find(install)).is_less(tests.find("- name: " + SHARD_VERIFY_STEP))
	assert_bool(checks.contains("setup-python")).is_false()


func _lines() -> PackedStringArray:
	var file: FileAccess = FileAccess.open(WORKFLOW, FileAccess.READ)
	assert_object(file).is_not_null()
	return file.get_as_text().split("\n")


func _job(lines: PackedStringArray, header: String) -> PackedStringArray:
	var start: int = lines.find(header)
	assert_int(start).is_greater(-1)
	var end: int = start + 1
	while end < lines.size() and not (lines[end].begins_with("  ") and lines[end][2] != " "):
		end += 1
	return lines.slice(start + 1, end)


## A step is exactly its name line and these lines (comments and blank lines aside).
func _assert_step(job: PackedStringArray, step_name: String, body: Array) -> void:
	var start: int = job.find("      - name: " + step_name)
	assert_int(start).is_greater(-1)
	var end: int = start + 1
	while end < job.size() and not job[end].begins_with("      - "):
		end += 1
	var step: Array = []
	for line: String in job.slice(start, end):
		if not line.strip_edges().is_empty() and not line.strip_edges().begins_with("#"):
			step.append(line.strip_edges())
	assert_array(step).contains_exactly(["- name: " + step_name] + body)
