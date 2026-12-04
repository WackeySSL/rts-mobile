extends GdUnitTestSuite
## B38: CI installs Debian packages only through scripts/ci/apt-install.sh (retries, apt's HTTP
## timeouts, a cap per command), and each step that calls it has a timeout-minutes of at most 15, so
## a hung apt-get fails that step in minutes instead of eating the job's limit. The helper's offline
## test passes here too, so verify.sh covers it, and ci.yml's checks job runs it.

const WORKFLOWS: String = "res://.github/workflows/"
const HELPER: String = "bash scripts/ci/apt-install.sh "
const STEP_LIMIT: int = 15


func test_no_workflow_runs_apt_get_itself() -> void:
	var offenders: Array[String] = []
	var helped: int = 0
	for file_name: String in _workflows():
		var lines: PackedStringArray = _lines(file_name)
		for number: int in lines.size():
			var code: String = lines[number].split("#")[0]
			if code.contains("apt-get") or code.contains("apt install"):
				offenders.append("%s:%d" % [file_name, number + 1])
			if code.contains(HELPER):
				helped += 1
	assert_array(offenders).is_empty()
	assert_int(helped).is_greater_equal(12)  # ci.yml 9, missions, ai-maps and balance 1 each.


func test_every_step_that_installs_packages_has_a_short_timeout() -> void:
	var missing: Array[String] = []
	for file_name: String in _workflows():
		var lines: PackedStringArray = _lines(file_name)
		for number: int in lines.size():
			if not lines[number].split("#")[0].contains(HELPER):
				continue
			var limit: int = -1
			var at: int = number
			while at > 0 and not lines[at].strip_edges().begins_with("- name:"):
				at -= 1
				var key: String = lines[at].strip_edges()
				if key.begins_with("timeout-minutes:"):
					limit = int(key.trim_prefix("timeout-minutes:").split("#")[0].strip_edges())
			if limit < 1 or limit > STEP_LIMIT:
				missing.append("%s:%d" % [file_name, number + 1])
	assert_array(missing).is_empty()


func test_the_helpers_offline_test_passes_and_ci_runs_it() -> void:
	var output: Array = []
	var path: String = ProjectSettings.globalize_path("res://scripts/ci/test-apt-install.sh")
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
	var ci: String = FileAccess.get_file_as_string(WORKFLOWS + "ci.yml")
	assert_bool(ci.contains("run: bash scripts/ci/test-apt-install.sh")).is_true()


func _workflows() -> Array[String]:
	var names: Array[String] = []
	for file_name: String in DirAccess.get_files_at(WORKFLOWS):
		if file_name.ends_with(".yml"):
			names.append(file_name)
	return names


func _lines(file_name: String) -> PackedStringArray:
	return FileAccess.get_file_as_string(WORKFLOWS + file_name).split("\n")
