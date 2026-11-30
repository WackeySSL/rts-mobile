extends GdUnitTestSuite
## The golden hash of every demo script (plan row V1, ADR 0058 section 6): each script under
## `tools/capture/demos/` is played headless with no render, its orders through a DemoPlayer and the
## computer on both seats, to its end tick, and the runner's last hash must equal the script's
## `golden_hash`. So a script always makes the same match, and the video shows what the script says.
## The pixels are never compared (Mesa versions differ); the match is.
## Re-pinning follows the smoke triples' rule: a sim PR that moves these goldens on purpose re-pins
## them headless in the same PR (the failure message names the command and the new hash; build the
## native library first, the main scene runs it). The capture lane watches a script's stills again
## before each recording, not on every re-pin.

const DEMOS: String = "res://tools/capture/demos/"
## The one command that prints every demo's new hash (after `bash scripts/build-native.sh`).
const REPIN: String = "bash scripts/run-tests.sh -a res://tests/tools/test_demo_golden.gd"
const Director: GDScript = preload("res://tools/capture/capture_director.gd")


func after_test() -> void:
	CommandQueue.clear()


func test_every_demo_has_a_golden_hash() -> void:
	var names: PackedStringArray = _demo_files()
	assert_int(names.size()).is_greater(0)
	for file_name: String in names:
		var loaded: Dictionary = DemoScript.load_script(DEMOS + file_name)
		assert_array(Array(loaded["problems"])).override_failure_message(file_name).is_empty()
		var demo: DemoScript = loaded["demo"]
		if demo != null:
			assert_int(demo.golden_hash).override_failure_message(file_name).is_not_equal(0)


func test_every_demo_plays_to_its_golden_hash() -> void:
	for file_name: String in _demo_files():
		var demo: DemoScript = DemoScript.load_script(DEMOS + file_name)["demo"]
		if demo == null:
			continue
		var main: Node = Director.build_match(demo)
		add_child(main)
		var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
		runner.paused = true
		CommandQueue.clear()
		var player: DemoPlayer = DemoPlayer.new()
		player.attach(demo, runner)
		var hash: int = player.play_to_end()
		assert_int(runner.world.tick).override_failure_message(file_name).is_equal(demo.end_tick)
		assert_int(player.skipped).override_failure_message(file_name).is_equal(0)
		var repin: String = (
			"%s: hash %d, golden %d. A sim change moves it on purpose: set golden_hash = %d in %s"
			% [file_name, hash, demo.golden_hash, hash, DEMOS + file_name]
		)
		repin += " (run `bash scripts/build-native.sh` first, then `%s`)" % REPIN
		assert_int(hash).override_failure_message(repin).is_equal(demo.golden_hash)
		main.queue_free()
		await get_tree().process_frame


func _demo_files() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at(DEMOS):
		if file_name.ends_with(".tres"):
			found.append(file_name)
	found.sort()
	return found
