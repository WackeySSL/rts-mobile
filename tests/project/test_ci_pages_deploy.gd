extends GdUnitTestSuite
## B19: Pages deploys only through .github/workflows/pages-deploy.yml (Pages source "GitHub
## Actions"), and main's CI keeps one full run per burst on purpose. Pins what a review can only
## see by eye:
##  - the deploy workflow runs by dispatch on main only, in the github-pages environment, in group
##    pages-deploy that never cancels a running deploy, with the Pages actions pinned by SHA, and
##    uploads and deploys an artifact named per attempt, so a re-run can deploy (row 118), in two
##    jobs, the deploy after the upload's job has finished (row 137);
##  - no other workflow may deploy Pages (no `pages: write`), and each one that pushes to gh-pages
##    may dispatch the deploy (`actions: write`);
##  - pages-publish.sh and pages-squash.sh dispatch the deploy and never ask for a Pages build;
##  - ci.yml says why a burst of pushes to main runs in full only on its tip.
## The script's behaviour is scripts/ci/test-pages-publish.sh's (ci.yml's checks job); this suite
## runs it too, so verify.sh covers it.

const WORKFLOWS: String = "res://.github/workflows/"
const DEPLOY: String = "res://.github/workflows/pages-deploy.yml"
const PUBLISH: String = "res://scripts/ci/pages-publish.sh"
const SQUASH: String = "res://scripts/ci/pages-squash.sh"
const CI: String = "res://.github/workflows/ci.yml"
## The workflows that push to gh-pages and so dispatch the deploy.
const PUSHERS: Array[String] = ["preview.yml", "preview-sweep.yml", "preview-squash.yml"]
const DISPATCH: String = "actions/workflows/pages-deploy.yml/dispatches"


func test_the_deploy_runs_by_dispatch_on_main_and_never_cancels_a_running_deploy() -> void:
	var text: String = FileAccess.get_file_as_string(DEPLOY)
	assert_bool(text.contains("on:\n  workflow_dispatch:\n")).is_true()
	for trigger: String in ["push:", "pull_request", "schedule:", "workflow_run"]:
		assert_bool(text.contains(trigger)).override_failure_message(trigger).is_false()
	(
		assert_bool(
			text.contains("concurrency:\n  group: pages-deploy\n  cancel-in-progress: false\n")
		)
		. is_true()
	)
	assert_bool(text.contains("    if: github.ref == 'refs/heads/main'\n")).is_true()
	assert_bool(text.contains("permissions: {}\n")).is_true()
	for grant: String in ["      contents: read", "      pages: write", "      id-token: write"]:
		assert_bool(text.contains(grant)).override_failure_message(grant).is_true()
	assert_bool(text.contains("contents: write")).is_false()
	assert_bool(text.contains("      name: github-pages\n")).is_true()
	assert_bool(text.contains("          ref: gh-pages\n")).is_true()
	assert_bool(text.contains("          path: site\n")).is_true()
	assert_bool(text.contains("          persist-credentials: false\n")).is_true()
	# Row 118: one artifact per attempt, and the deploy takes that one, so a re-run can deploy.
	var artifact: String = "github-pages-${{ github.run_attempt }}"
	assert_bool(text.contains("          name: %s\n" % artifact)).is_true()
	# Row 137: the deploy takes the name from build's output, so a re-run of the deploy job alone
	# (a new attempt) still asks for the artifact build uploaded, not one named after its own attempt.
	assert_bool(text.contains("    outputs:\n      artifact: %s\n" % artifact)).is_true()
	(
		assert_bool(text.contains("          artifact_name: ${{ needs.build.outputs.artifact }}\n"))
		. is_true()
	)
	assert_bool(text.contains("artifact_name: github-pages")).is_false()


## Row 137: the upload and the deploy are two jobs, build then deploy (`needs: build`), each on
## main only, so deploy-pages asks for the artifact only once the job that uploaded it has finished
## (in one job it asked under a second after the upload and failed "No artifacts named
## github-pages-1", 8 of 20 runs on 2026-12-09). Each job holds only the grants it needs.
func test_the_upload_and_the_deploy_are_two_jobs_and_the_deploy_waits_for_the_upload() -> void:
	var text: String = FileAccess.get_file_as_string(DEPLOY)
	var build_at: int = text.find("\n  build:\n")
	var deploy_at: int = text.find("\n  deploy:\n    needs: build\n")
	assert_int(build_at).is_greater(0)
	assert_int(deploy_at).is_greater(build_at)
	var build: String = text.substr(build_at, deploy_at - build_at)
	var deploy: String = text.substr(deploy_at)
	for job: String in [build, deploy]:
		assert_bool(job.contains("    if: github.ref == 'refs/heads/main'\n")).is_true()
	assert_bool(build.contains("uses: actions/checkout@")).is_true()
	assert_bool(build.contains("uses: actions/upload-pages-artifact@")).is_true()
	assert_bool(build.contains("uses: actions/deploy-pages")).is_false()
	assert_bool(build.contains("      contents: read")).is_true()
	assert_bool(build.contains("pages: write")).is_false()
	assert_bool(build.contains("id-token")).is_false()
	assert_bool(deploy.contains("uses: actions/deploy-pages@")).is_true()
	assert_bool(deploy.contains("uses: actions/upload-pages-artifact")).is_false()
	assert_bool(deploy.contains("      name: github-pages\n")).is_true()
	assert_bool(deploy.contains("contents:")).is_false()


func test_the_pages_actions_are_pinned_by_sha() -> void:
	var text: String = FileAccess.get_file_as_string(DEPLOY)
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
	assert_int(uses).is_equal(3)
	assert_bool(text.contains("uses: actions/upload-pages-artifact@")).is_true()
	assert_bool(text.contains("uses: actions/deploy-pages@")).is_true()


func test_only_the_deploy_workflow_may_write_pages_and_the_pushers_may_dispatch_it() -> void:
	for file: String in DirAccess.get_files_at(WORKFLOWS):
		if not file.ends_with(".yml"):
			continue
		var text: String = FileAccess.get_file_as_string(WORKFLOWS + file)
		var writes: bool = text.contains("pages: write")
		assert_bool(writes).override_failure_message(file).is_equal(file == "pages-deploy.yml")
		assert_bool(text.contains("pages/builds")).override_failure_message(file).is_false()
	for file: String in PUSHERS:
		var text: String = FileAccess.get_file_as_string(WORKFLOWS + file)
		assert_bool(text.contains("actions: write")).override_failure_message(file).is_true()
		assert_bool(text.contains("actions: read")).override_failure_message(file).is_false()


func test_the_scripts_dispatch_the_deploy_and_never_request_a_pages_build() -> void:
	var publish: String = FileAccess.get_file_as_string(PUBLISH)
	(
		assert_bool(publish.contains('DEPLOY_WORKFLOW="${DEPLOY_WORKFLOW:-pages-deploy.yml}"'))
		. is_true()
	)
	assert_bool(publish.contains('DEPLOY_REF="${DEPLOY_REF:-main}"')).is_true()
	assert_bool(publish.contains("actions/workflows/$DEPLOY_WORKFLOW/dispatches")).is_true()
	assert_bool(publish.contains("request_pages_build")).is_false()
	assert_bool(publish.contains("running_build_since")).is_false()
	# publish always dispatches; remove and sweep only after a push.
	assert_bool(publish.contains("create\n    request_deploy\n    ;;")).is_true()
	assert_int(publish.count('if [ "$PUSHED" -eq 1 ]; then request_deploy; fi')).is_equal(2)
	var squash: String = FileAccess.get_file_as_string(SQUASH)
	assert_bool(squash.contains(DISPATCH + '" --raw-field ref=main')).is_true()
	assert_bool(squash.contains("pages/builds")).is_false()


func test_ci_says_a_burst_of_pushes_to_main_runs_in_full_only_on_its_tip() -> void:
	var text: String = FileAccess.get_file_as_string(CI)
	(
		assert_bool(
			text.contains(
				"  # One pending run per group (GitHub): a burst of pushes to main runs in full"
			)
		)
		. is_true()
	)


func test_the_offline_pages_publish_test_passes() -> void:
	var output: Array = []
	var path: String = ProjectSettings.globalize_path("res://scripts/ci/test-pages-publish.sh")
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
