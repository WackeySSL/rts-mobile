extends GdUnitTestSuite
## game/sim/mapgen is under the sim purity scan of tests/project/test_sim_purity.gd (it walks
## game/sim recursively). This suite adds the generator's own guard, so it cannot go vacuous: the
## folder holds code, none of it names a Node, the global generator or a float, and the only
## randomness is a DetRandom passed in.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const BANNED: String = (
	r"\b(Node[A-Za-z0-9]*|SceneTree|Input|OS|Time|Engine|DetRng|float"
	+ r"|rand(i|f|i_range|f_range|fn|omize)|RandomNumberGenerator)\b"
	+ r"|\.(shuffle|pick_random)\s*\(\s*\)|\b(load|preload)\s*\("
)


func test_generator_scripts_name_no_node_float_clock_or_global_random() -> void:
	var files: Array[String] = FileScan.list_files("res://game/sim/mapgen", ".gd")
	assert_int(files.size()).is_greater_equal(7)
	var names: Array[String] = []
	for path: String in files:
		names.append(path.get_file())
	assert_array(names).contains(["MapOutline.gd"])  # P694c: the outline pass is scanned too.
	var banned: RegEx = RegEx.create_from_string(BANNED)
	var strip: RegEx = RegEx.create_from_string(r'"(?:[^"\\]|\\.)*"')
	for path: String in files:
		var number: int = 0
		for line: String in FileScan.code_lines(FileAccess.get_file_as_string(path)):
			number += 1
			var hit: RegExMatch = banned.search(strip.sub(line, '""', true))
			(
				assert_bool(hit == null)
				. override_failure_message(
					"%s:%d names %s" % [path, number, hit.get_string() if hit else ""]
				)
				. is_true()
			)


func test_generator_scripts_extend_no_node() -> void:
	for path: String in FileScan.list_files("res://game/sim/mapgen", ".gd"):
		var script: GDScript = load(path)
		var base: Script = script
		while base != null:
			assert_bool(base.get_instance_base_type() == &"Node").is_false()
			base = base.get_base_script()
