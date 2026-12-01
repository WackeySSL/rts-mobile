extends GdUnitTestSuite
## ADR 0055 section 11: the AI has no map-specific code. Every map id the project knows (the
## catalog's entries, the files of `data/maps/` and `data/scenarios/skirmish_*`, the generator's
## preset ids) and the names of the shipped maps must not appear in `game/ai` at all, comments
## included, so no manager can branch on a map.

const AI_DIR: String = "res://game/ai/"
const CATALOG: String = "res://data/maps/catalog.tres"
## The shipped maps' names and the generator's landscape ids, as words.
const WORDS: Array[String] = [
	"kestrel",
	"heron",
	"curlew",
	"crags",
	"highlands",
	"river_valley",
	"map_2",
	"map_3",
]


func _ids() -> Array[String]:
	var found: Array[String] = WORDS.duplicate()
	var catalog: MapCatalog = load(CATALOG) as MapCatalog
	for entry: Dictionary in catalog.entries:
		found.append(String(entry[&"id"]))
	for dir: String in ["res://data/maps/", "res://data/mapgen/"]:
		for file: String in DirAccess.get_files_at(dir):
			var id: String = file.get_basename()
			if id != "catalog" and id != "":
				found.append(id)
	for file: String in DirAccess.get_files_at("res://data/scenarios/"):
		if file.begins_with("skirmish_"):
			found.append(file.get_basename().trim_prefix("skirmish_"))
	return found


func test_the_ai_names_no_map() -> void:
	var ids: Array[String] = _ids()
	assert_int(ids.size()).is_greater(8)
	var scanned: int = 0
	for file: String in DirAccess.get_files_at(AI_DIR):
		if not file.ends_with(".gd"):
			continue
		scanned += 1
		var text: String = FileAccess.get_file_as_string(AI_DIR + file).to_lower()
		for id: String in ids:
			if text.contains(id.to_lower()):
				fail("%s names the map %s" % [file, id])
	assert_int(scanned).is_greater(20)


## ADR 0056 section 11 (P706): no mission id either — no `c<chapter>m<place>` word, no catalog
## mission's id and no `mission_<id>` file name, comments included.
func test_the_ai_names_no_mission() -> void:
	var pattern: RegEx = RegEx.create_from_string("\\bc[0-9]+m[0-9]+\\b")
	var ids: Array[String] = ["mission_c"]
	for id: StringName in MissionCatalog.load_default().mission_ids():
		ids.append(String(id))
	var scanned: int = 0
	for file: String in DirAccess.get_files_at(AI_DIR):
		if not file.ends_with(".gd"):
			continue
		scanned += 1
		var text: String = FileAccess.get_file_as_string(AI_DIR + file).to_lower()
		if pattern.search(text) != null:
			fail("%s names a mission id" % file)
		for id: String in ids:
			if text.contains(id):
				fail("%s names the mission %s" % [file, id])
	assert_int(scanned).is_greater(20)
	assert_object(pattern.search("the wave of c1m3 comes")).is_not_null()
