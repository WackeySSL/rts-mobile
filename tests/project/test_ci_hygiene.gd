extends GdUnitTestSuite
## CI1 (docs-only skips, nightly run, gh-pages squash). Pins what a review can only see by eye,
## offline: the "changes" filter and which jobs it gates ("checks" never), the way "verify"
## reads a skipped shard, the nightly schedule and its own concurrency group, and the guard of
## the gh-pages squash (it only ever writes refs/heads/gh-pages, leased on the sha it squashed,
## and runs only on main, by hand). The scripts themselves are exercised by scripts/ci/test-
## docs-only.sh and test-pages-squash.sh; this suite runs both so that verify.sh covers them
## too.

const CI: String = "res://.github/workflows/ci.yml"
const SQUASH: String = "res://.github/workflows/preview-squash.yml"
const SQUASH_SCRIPT: String = "res://scripts/ci/pages-squash.sh"
const DOCS_SCRIPT: String = "res://scripts/ci/docs-only.sh"
const PREVIEW: String = "res://.github/workflows/preview.yml"
## The steps of preview.yml's deploy job that a docs-only PR skips (the build and the push).
const PREVIEW_HEAVY_STEPS: Array[String] = [
	"- name: Cache Godot editor and web export templates",
	"- name: Install Godot",
	"- name: Export web build",
	"- name: Publish to gh-pages/pr-<n>/",
	"- name: Comment, wait until live",
]
const HEAVY_IF: String = "    if: needs.changes.outputs.heavy == 'true'"
## Jobs that the filter switches off for a docs-only pull request, and jobs that it must never
## touch.
const GATED: Array[String] = [
	"  tests:", "  native-clang:", "  determinism-arm64:", "  render-tests:"
]
const GATED_VIA_VERIFY: Array[String] = [
	"  android-debug-apk:", "  android-aab:", "  android-perf-apk:"
]
const NEVER_GATED: Array[String] = ["  checks:", "  verify:", "  changes:", "  sanitizer-changes:"]


func test_changes_job_asks_docs_only_sh_and_defaults_to_heavy() -> void:
	var job: PackedStringArray = _job(_lines(CI), "  changes:")
	var text: String = "\n".join(job)
	assert_array(Array(job)).contains(["          fetch-depth: 2"])
	# Event data reaches the script through env, and every event but a pull request runs everything.
	assert_bool(text.contains("EVENT: ${{ github.event_name }}")).is_true()
	assert_bool(text.contains('[ "$EVENT" = pull_request ]')).is_true()
	assert_bool(text.contains("heavy=true")).is_true()
	assert_bool(text.contains("git diff --no-renames --name-only HEAD^1 HEAD")).is_true()
	assert_bool(text.contains('bash scripts/ci/docs-only.sh <<<"$files"')).is_true()
	# Only a successful docs-only answer turns heavy off.
	assert_bool(text.contains("then heavy=false; fi")).is_true()
	assert_bool(text.contains("${{ github.event.pull_request")).is_false()


func test_the_heavy_jobs_are_gated_and_checks_and_verify_are_not() -> void:
	var lines: PackedStringArray = _lines(CI)
	for name: String in GATED:
		var job: PackedStringArray = _job(lines, name)
		assert_array(Array(job)).contains(["    needs: changes", HEAVY_IF])
	for name: String in GATED_VIA_VERIFY:
		var job: PackedStringArray = _job(lines, name)
		assert_array(Array(job)).contains(["    needs: verify"])
		assert_str("\n".join(job.slice(0, 3))).contains("needs.verify.outputs.heavy == 'true'")
	for name: String in NEVER_GATED:
		var job: PackedStringArray = _job(lines, name)
		assert_bool(String("\n".join(job)).contains("outputs.heavy == 'true'\n")).is_false()
	# checks has neither needs nor a job-level if: it runs on every pull request.
	for line: String in _job(lines, "  checks:"):
		assert_bool(line.begins_with("    if:") or line.begins_with("    needs:")).is_false()
	# verify forwards the answer for the Android jobs and fails closed.
	var verify: String = "\n".join(_job(lines, "  verify:"))
	assert_bool(verify.contains("heavy: ${{ needs.changes.outputs.heavy }}")).is_true()
	assert_bool(verify.contains("HEAVY: ${{ needs.changes.outputs.heavy }}")).is_true()


## No workflow-level path filter on the workflows that carry or feed the required check: a required
## check skipped that way stays pending for ever. (balance.yml has one and is never required.)
func test_the_ci_and_preview_workflows_have_no_paths_filter() -> void:
	for file: String in ["ci.yml", "preview.yml", "preview-sweep.yml", "preview-squash.yml"]:
		for line: String in _lines("res://.github/workflows/" + file):
			var code: String = line.strip_edges()
			assert_bool(code.begins_with("paths-ignore:") or code.begins_with("paths:")).is_false()


## The web preview (preview.yml) asks the same script on the PR's file list: a docs-only PR builds
## and pushes nothing and only gets the sticky comment (`pages-publish.sh skip`); a list it cannot
## read is never docs only. The closed-PR cleanup is not gated.
func test_the_preview_skips_the_build_and_push_for_a_docs_only_pr() -> void:
	var lines: PackedStringArray = _lines(PREVIEW)
	var deploy: PackedStringArray = _job(lines, "  deploy:")
	var text: String = "\n".join(deploy)
	assert_bool(text.contains("id: docs")).is_true()
	assert_bool(text.contains("bash scripts/ci/docs-only.sh")).is_true()
	assert_bool(text.contains("pulls/$PR/files")).is_true()
	assert_bool(text.contains("docs=false")).is_true()  # The default: build.
	var gate: String = "if: steps.docs.outputs.docs != 'true'"
	for step: String in PREVIEW_HEAVY_STEPS:
		var at: int = -1
		for index: int in deploy.size():
			if deploy[index].contains(step):
				at = index
		assert_int(at).override_failure_message(step).is_greater(-1)
		assert_str(deploy[at + 1].strip_edges()).override_failure_message(step).is_equal(gate)
	var skip: int = -1
	for index: int in deploy.size():
		if deploy[index].contains("pages-publish.sh skip"):
			skip = index
	assert_int(skip).is_greater(-1)
	assert_bool("\n".join(deploy.slice(skip - 4, skip)).contains("docs == 'true'")).is_true()
	assert_bool("\n".join(_job(lines, "  cleanup:")).contains("steps.docs")).is_false()


func test_the_docs_only_script_judges_fixture_lists() -> void:
	_assert_docs(["docs/adr/0099-new.md"], 0)
	_assert_docs(["docs/plans/2026-12-01-x.md", "CLAUDE.md", ".claude/agents/a.md"], 0)
	_assert_docs(["docs/adr/0099-new.md", "game/sim/world.gd"], 1)
	_assert_docs(["docs/adr/0099-new.md", ".github/workflows/ci.yml"], 1)
	_assert_docs(["tests/foo/notes.md"], 1)
	_assert_docs(["assets/CREDITS.md"], 1)
	_assert_docs(["docs/HOW_TO_PLAY.md"], 1)
	_assert_docs([], 1)


func test_nightly_schedule_is_jittered_and_dispatch_exists() -> void:
	var text: String = FileAccess.get_file_as_string(CI)
	var cron: RegEx = RegEx.create_from_string('(?m)^    - cron: "(\\d+) (\\d+) \\* \\* \\*"$')
	var found: RegExMatch = cron.search(text)
	assert_object(found).is_not_null()
	assert_str(found.get_string(1)).is_not_equal("0")
	assert_str(found.get_string(1)).is_not_equal("30")
	assert_bool(text.contains("\n  schedule:\n")).is_true()
	assert_bool(text.contains("\n  workflow_dispatch:\n")).is_true()
	assert_bool(text.contains("\n  push:\n    branches: [main]\n")).is_true()
	# Nightly: sanitizers run without a diff, the perf APK is built, nothing is published.
	var sanitizers: String = "\n".join(_job(_lines(CI), "  sanitizers:"))
	assert_bool(sanitizers.contains("github.event_name == 'schedule'")).is_true()
	for name: String in ["  android-dev-release:", "  android-perf-release:"]:
		var job: String = "\n".join(_job(_lines(CI), name))
		(
			assert_bool(
				job.contains("github.event_name == 'push' && github.ref == 'refs/heads/main'")
			)
			. is_true()
		)
		assert_bool(job.contains("schedule")).is_false()


## The nightly and manual runs share a group of their own, so a push to main neither cancels
## them nor is cancelled by them; only pull requests cancel in progress.
func test_concurrency_keeps_nightly_and_push_runs_apart() -> void:
	var text: String = FileAccess.get_file_as_string(CI)
	(
		assert_bool(
			text.contains(
				(
					"  group: ci-${{ github.ref }}${{ (github.event_name == 'schedule' || "
					+ "github.event_name == 'workflow_dispatch') && '-full' || '' }}\n"
				)
			)
		)
		. is_true()
	)
	(
		assert_bool(
			text.contains("  cancel-in-progress: ${{ github.event_name == 'pull_request' }}\n")
		)
		. is_true()
	)


func test_squash_workflow_is_manual_main_only_and_serialised_with_the_sweep() -> void:
	var text: String = FileAccess.get_file_as_string(SQUASH)
	assert_bool(text.contains("\n  workflow_dispatch:\n")).is_true()
	assert_bool(text.contains("schedule:")).is_false()
	assert_bool(text.contains("pull_request")).is_false()
	assert_bool(text.contains("    if: github.ref == 'refs/heads/main'\n")).is_true()
	assert_bool(text.contains("  group: preview-sweep\n  cancel-in-progress: false\n")).is_true()
	# Dry run is the default; inputs reach the script through env only.
	assert_bool(text.contains("        type: boolean\n        default: true\n")).is_true()
	assert_bool(text.contains("DRY_RUN: ${{ inputs.dry_run }}")).is_true()
	assert_bool(text.contains("PRUNE_CLOSED: ${{ inputs.prune_closed }}")).is_true()
	assert_bool(text.contains("run: bash scripts/ci/pages-squash.sh\n")).is_true()
	assert_bool(text.contains("run: ${{")).is_false()
	for line: String in text.split("\n"):
		if line.contains("uses:"):
			(
				assert_bool(RegEx.create_from_string("@[0-9a-f]{40} # v").search(line) != null)
				. is_true()
			)


## The guard: the branch is a constant, there is exactly one push, it is leased on the squashed
## sha, it names refs/heads/gh-pages as its only destination, and nothing forces, mirrors or
## deletes.
func test_squash_script_only_ever_pushes_gh_pages_with_a_lease() -> void:
	var text: String = FileAccess.get_file_as_string(SQUASH_SCRIPT)
	assert_bool(text.contains('readonly BRANCH="gh-pages"')).is_true()
	assert_bool(text.contains('readonly REF="refs/heads/$BRANCH"')).is_true()
	var pushes: Array[String] = []
	for line: String in text.split("\n"):
		var code: String = line.strip_edges()
		if code.begins_with("#"):
			continue
		if code.contains("push"):
			pushes.append(code)
		for forbidden: String in [
			"--force ", " -f ", "--mirror", "--all", "--delete", "--tags", "push -f"
		]:
			assert_bool(code.contains(forbidden)).is_false()
	var push_calls: Array[String] = []
	for p: String in pushes:
		if p.contains("site_git push"):
			push_calls.append(p)
	assert_array(push_calls).has_size(1)
	assert_str(push_calls[0]).contains('--force-with-lease="$REF:$expected"')
	assert_str(push_calls[0]).contains('origin "HEAD:$REF"')
	# The branch is never an input: no BRANCH or REF assignment from the environment.
	assert_bool(text.contains("BRANCH=${")).is_false()
	assert_bool(text.contains('BRANCH="${')).is_false()
	# Prune keeps every folder that is not a closed PR's: only state "closed" removes anything.
	assert_bool(text.contains('if [ "$state" = closed ]; then')).is_true()
	assert_bool(text.contains('DRY_RUN="${DRY_RUN:-true}"')).is_true()


func test_the_offline_shell_tests_pass() -> void:
	for script: String in ["test-docs-only.sh", "test-pages-squash.sh"]:
		var output: Array = []
		var code: int = OS.execute(
			"bash", [ProjectSettings.globalize_path("res://scripts/ci/" + script)], output, true
		)
		(
			assert_int(code)
			. override_failure_message("%s exited %d: %s" % [script, code, output])
			. is_equal(0)
		)


func _assert_docs(paths: Array[String], want: int) -> void:
	var access: DirAccess = DirAccess.create_temp("ci_docs_only_")
	var list: String = access.get_current_dir().path_join("paths.txt")
	var file: FileAccess = FileAccess.open(list, FileAccess.WRITE)
	file.store_string("\n".join(paths) + ("\n" if not paths.is_empty() else ""))
	file.close()
	var output: Array = []
	var code: int = OS.execute(
		"bash", [ProjectSettings.globalize_path(DOCS_SCRIPT), list], output, true
	)
	(
		assert_int(code)
		. override_failure_message("%s -> exit %d (%s)" % [paths, code, output])
		. is_equal(want)
	)


func _lines(path: String) -> PackedStringArray:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	assert_object(file).is_not_null()
	return file.get_as_text().split("\n")


func _job(lines: PackedStringArray, header: String) -> PackedStringArray:
	var start: int = lines.find(header)
	assert_int(start).is_greater(-1)
	var end: int = start + 1
	while end < lines.size() and not (lines[end].begins_with("  ") and lines[end][2] != " "):
		end += 1
	return lines.slice(start + 1, end)
