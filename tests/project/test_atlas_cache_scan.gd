extends GdUnitTestSuite
## B17: the atlas cache (`tests/ui/support/atlas_cache.gd`) shares one bake between the matches of
## a suite. It stays where a shared atlas cannot hide a bug:
## - every suite that calls `AtlasCache.begin()` in `before()` calls `AtlasCache.end(self, N)` in
##   `after()`, so the hook never outlives its suite;
## - no suite under tests/view/, and none that checks the bake itself (an atlas, a sort or art
##   suite), opts in: those must bake for real;
## - no suite that counts objects, orphans or RIDs within a case opts in: a held atlas would skew
##   the count (DENY names today's, COUNTS finds a new one);
## - nothing under game/ sets `WorldSort.bake_through`: production leaves it empty.
## A line lint on the source without comments, as the other scans.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const TESTS_DIR: String = "res://tests"
const GAME_DIR: String = "res://game"
const BEGIN: String = "AtlasCache.begin()"
const END: String = "AtlasCache.end(self, "
const SUPPORT: String = "res://tests/ui/support/atlas_cache.gd"
## The suites that count objects, orphans or RIDs within a case (lead, B17): never cached.
const DENY: Array[String] = [
	"res://tests/ui/test_ghost_controls.gd",
	"res://tests/ui/test_hud_part_ownership.gd",
	"res://tests/ui/test_main_scene_orphans.gd",
	"res://tests/ui/menu/test_music_picker.gd",
	"res://tests/ui/tutorial/test_guide_unit_anchor.gd",
	"res://tests/view/test_life_budget.gd",
]
## A count of objects, orphans or RIDs.
const COUNTS: String = (
	r"Performance\.(get_monitor|OBJECT_|RENDER_)|OBJECT_(COUNT|ORPHAN|NODE|RESOURCE)"
	+ r"|orphan_node|get_orphan|print_orphan|rid_count|get_rid"
)
## The names of a suite that checks the bake itself.
const BAKE_NAMES: String = r"iso_atlas|world_sort|atlas|_art|art_"
const SETS_HOOK: String = r"bake_through\s*=[^=]"

var _counts: RegEx
var _bake_names: RegEx
var _sets_hook: RegEx


func before() -> void:
	_counts = RegEx.create_from_string(COUNTS)
	_bake_names = RegEx.create_from_string(BAKE_NAMES)
	_sets_hook = RegEx.create_from_string(SETS_HOOK)


func test_every_suite_that_opts_in_may_and_ends_its_cache() -> void:
	var found: Array[String] = []
	for path: String in FileScan.list_files(TESTS_DIR, ".gd"):
		if path != SUPPORT and path != get_script().resource_path:
			found.append_array(_findings(path, FileAccess.get_file_as_string(path)))
	assert_array(found).override_failure_message("\n".join(found)).is_empty()


func test_some_suites_opt_in() -> void:
	var opted: int = 0
	for path: String in FileScan.list_files(TESTS_DIR, ".gd"):
		if _code(FileAccess.get_file_as_string(path)).contains(BEGIN):
			opted += 1
	assert_int(opted).is_greater_equal(10)


func test_every_deny_entry_still_counts() -> void:
	for path: String in DENY:
		var source: String = FileAccess.get_file_as_string(path)
		assert_bool(_counts.search(_code(source)) != null).override_failure_message(path).is_true()


func test_nothing_in_the_game_sets_the_hook() -> void:
	var found: Array[String] = []
	for path: String in FileScan.list_files(GAME_DIR, ".gd"):
		var code: String = _code(FileAccess.get_file_as_string(path))
		for line: String in code.split("\n"):
			if _sets_hook.search(line) != null and not line.begins_with("static var "):
				found.append("%s: %s" % [path, line.strip_edges()])
	assert_array(found).override_failure_message("\n".join(found)).is_empty()


func test_the_scan_sees_each_finding() -> void:
	var ok: String = (
		"func before() -> void:\n\tAtlasCache.begin()\n\n\n"
		+ "func after() -> void:\n\tAtlasCache.end(self, 1)\n"
	)
	assert_array(_findings("res://tests/ui/test_x.gd", ok)).is_empty()
	var unended: String = ok.replace("end(self, 1)", "x()")
	assert_int(_findings("res://tests/ui/test_x.gd", unended).size()).is_equal(1)
	assert_int(_findings("res://tests/view/test_x.gd", ok).size()).is_equal(1)
	assert_int(_findings("res://tests/ui/test_iso_atlas_x.gd", ok).size()).is_equal(1)
	assert_int(_findings(DENY[0], ok).size()).is_equal(1)
	var counting: String = ok + "var n: float = Performance.get_monitor(Performance.OBJECT_COUNT)\n"
	assert_int(_findings("res://tests/ui/test_x.gd", counting).size()).is_equal(1)
	var late: String = ok.replace("before() -> void:", "before_test() -> void:")
	assert_int(_findings("res://tests/ui/test_x.gd", late).size()).is_equal(1)
	assert_object(_sets_hook.search("\tWorldSort.bake_through = cache.through")).is_not_null()
	assert_object(_sets_hook.search("if WorldSort.bake_through == x:")).is_null()


## What is wrong with `path` (its source `text`) opting in; empty when it does not or may.
func _findings(path: String, text: String) -> Array[String]:
	var code: String = _code(text)
	var out: Array[String] = []
	if not code.contains(BEGIN):
		return out
	if not _in_func(code, "before", BEGIN):
		out.append("%s: %s outside before()" % [path, BEGIN])
	if not _in_func(code, "after", END):
		out.append("%s: no %sN) in after()" % [path, END])
	if path.begins_with("res://tests/view/") or _bake_names.search(path.get_file()) != null:
		out.append("%s: a view or bake suite must bake for real" % path)
	if DENY.has(path) or _counts.search(code) != null:
		out.append("%s: counts objects, orphans or RIDs" % path)
	return out


## Whether the body of `func name()` holds `call`.
static func _in_func(code: String, name: String, call: String) -> bool:
	var head: String = "func %s() -> void:\n" % name
	var at: int = code.find(head)
	if at < 0:
		return false
	var body_end: int = code.find("\nfunc ", at + head.length())
	var body: String = code.substr(at, body_end - at if body_end >= 0 else -1)
	return body.contains(call)


static func _code(text: String) -> String:
	return "\n".join(FileScan.code_lines(text))
