extends GdUnitTestSuite
## B38: CI installs Debian packages only through scripts/ci/apt-install.sh (retries, apt's HTTP
## timeouts, a short cap on update and a long one on install). Each step that calls it has a
## timeout-minutes at or above the helper's worst case, so the log ends in its give-up message, and
## at most 30, so a hung apt-get fails that step instead of eating the job's limit. The helper's
## offline test passes here too, so verify.sh covers it, and ci.yml's checks job runs it.

const WORKFLOWS: String = "res://.github/workflows/"
const HELPER: String = "bash scripts/ci/apt-install.sh "
const HELPER_FILE: String = "res://scripts/ci/apt-install.sh"
const STEP_LIMIT: int = 30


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


func test_every_step_that_installs_packages_has_a_timeout_above_the_helpers_worst_case() -> void:
	var floor_minutes: int = ceili(float(_worst_case_s()) / 60.0)
	assert_int(floor_minutes).is_less_equal(STEP_LIMIT)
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
			if limit < floor_minutes or limit > STEP_LIMIT:
				missing.append("%s:%d" % [file_name, number + 1])
	assert_array(missing).is_empty()


func test_every_ffmpeg_install_restores_and_saves_the_deb_cache() -> void:
	# B39: a slow mirror cost a 22-minute give-up; ffmpeg's packages come from the runner cache.
	var lines: PackedStringArray = _lines("ci.yml")
	var installs: int = 0
	for number: int in lines.size():
		if not lines[number].contains(HELPER + "binutils ffmpeg"):
			continue
		installs += 1
		assert_str(lines[number]).contains('APT_DEB_CACHE="$HOME/.cache/apt-debs"')
		var before: String = "\n".join(lines.slice(maxi(number - 20, 0), number))
		var after: String = "\n".join(lines.slice(number, number + 8))
		assert_str(before).contains("uses: actions/cache/restore@")
		assert_str(before).contains(
			"key: apt-${{ runner.os }}-${{ runner.arch }}-binutils-ffmpeg-v1"
		)
		assert_str(after).contains("uses: actions/cache/save@")
		assert_str(after).contains("if: steps.apt-debs.outputs.cache-hit != 'true'")
	assert_int(installs).is_equal(2)  # The checks job and the tests shards.


func test_the_helpers_offline_test_passes_and_ci_runs_it() -> void:
	var output: Array = []
	var path: String = ProjectSettings.globalize_path("res://scripts/ci/test-apt-install.sh")
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
	var ci: String = FileAccess.get_file_as_string(WORKFLOWS + "ci.yml")
	assert_bool(ci.contains("run: bash scripts/ci/test-apt-install.sh")).is_true()


func test_the_source_drops_offline_test_passes_and_ci_runs_it() -> void:
	# The packages.microsoft.com 403 of 2026-12-16 (apt-drop-unsigned.sh).
	var output: Array = []
	var path: String = ProjectSettings.globalize_path("res://scripts/ci/test-apt-drop-unsigned.sh")
	var code: int = OS.execute("bash", [path], output, true)
	assert_int(code).override_failure_message("exited %d: %s" % [code, output]).is_equal(0)
	var ci: String = FileAccess.get_file_as_string(WORKFLOWS + "ci.yml")
	assert_bool(ci.contains("run: bash scripts/ci/test-apt-drop-unsigned.sh")).is_true()


func test_every_playwright_install_drops_the_unsigned_source_first() -> void:
	# Playwright's install-deps runs its own apt-get update, outside apt-install.sh.
	var missing: Array[String] = []
	var installs: int = 0
	for file_name: String in _workflows():
		var lines: PackedStringArray = _lines(file_name)
		for number: int in lines.size():
			var code: String = lines[number].split("#")[0]
			if not (code.contains("playwright") and code.contains(" install")):
				continue
			installs += 1
			var at: int = number
			var dropped: bool = false
			while at > 0 and not lines[at].strip_edges().begins_with("- name:"):
				at -= 1
				dropped = dropped or lines[at].split("#")[0].contains("apt-drop-unsigned.sh")
			if not dropped:
				missing.append("%s:%d" % [file_name, number + 1])
	assert_int(installs).is_greater(0)
	assert_array(missing).is_empty()


## The helper's longest run from its defaults: every try's update and install caps, plus the pauses.
func _worst_case_s() -> int:
	var text: String = FileAccess.get_file_as_string(HELPER_FILE)
	var tries: int = _default(text, "APT_TRIES")
	var pauses: int = _default(text, "APT_BACKOFF") * tries * (tries - 1) / 2
	var caps: int = _default(text, "APT_UPDATE_TIMEOUT") + _default(text, "APT_INSTALL_TIMEOUT")
	return tries * caps + pauses


func _default(text: String, name: String) -> int:
	var at: int = text.find("${%s:-" % name)
	assert_int(at).override_failure_message("no default for " + name).is_greater(-1)
	return int(text.substr(at + name.length() + 4).split("}")[0])


func _workflows() -> Array[String]:
	var names: Array[String] = []
	for file_name: String in DirAccess.get_files_at(WORKFLOWS):
		if file_name.ends_with(".yml"):
			names.append(file_name)
	return names


func _lines(file_name: String) -> PackedStringArray:
	return FileAccess.get_file_as_string(WORKFLOWS + file_name).split("\n")
