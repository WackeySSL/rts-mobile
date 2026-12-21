extends GdUnitTestSuite
## MapGen.VERSION covers the generator code and the preset data together (ADR 0055 section 12).
## The digest below is over the comment-free, blank-free text of every generator script, the
## preset Resource script and the preset files. A change to any of them fails this test until
## VERSION is bumped and both pins here are updated in the same PR. Comment and blank-line edits
## do not move it.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")

## P826 (plan 2026-12-01-separate-fields): the generator's seat and gap checks, the odd snap gone,
## map_3's `ore_tries` 200. Before: 9 and 3e1f3f161659bc6a (P825 moved the digest alone).
## P697c: the home field within `ore_home_dist`, every safe field drawn from all the tiles of its
## reach that fit. Before: 10 and acef47fab1a022bc.
## P698: map_3's title "Highlands" became "High Ground", which moved the digest alone (a title is
## not read by the generator, so maps and codes are unchanged). Before: 13 and d7544242cf06399d.
## Row 256 (ADR 0071): a pocket's last resort and a rim raise's inside are woods, not rock; a foot
## pocket all woods is settled; `_absorb` gone. Before: 14 and 3383ad9d9e3e7ca9.
## Row 256, WOOD3 (ADR 0071): rock growth and the rock-to-water repair deleted, dead code since
## nothing writes rock; no map changes. Before: 15 and 4607863411236595.
const PINNED_VERSION: int = 16
const PINNED_DIGEST: String = "57b3598d11d45465"
const SOURCES: Array[String] = ["res://game/sim/mapgen", "res://data/mapgen"]
const BUMP_NOTE: String = (
	"The generator code or a preset changed: bump MapGen.VERSION, then update"
	+ " PINNED_VERSION and PINNED_DIGEST here."
)
const EXTRA: Array[String] = [
	"res://game/sim/defs/MapGenPresetDef.gd", "res://game/sim/defs/MapOutlineDef.gd"
]


func _digest() -> String:
	var files: Array[String] = []
	for dir: String in SOURCES:
		files.append_array(FileScan.list_files(dir, ".gd"))
		files.append_array(FileScan.list_files(dir, ".tres"))
	files.append_array(EXTRA)
	files.sort()
	var text: String = ""
	for path: String in files:
		text += "## " + path + "\n"
		var source: String = FileAccess.get_file_as_string(path)
		for line: String in FileScan.code_lines(source):
			var code: String = line.strip_edges()
			if code != "" and not code.begins_with("##"):
				text += code + "\n"
	return text.sha256_text().substr(0, 16)


func test_the_digest_covers_every_generator_file() -> void:
	var seen: Array[String] = []
	for path: String in FileScan.list_files("res://game/sim/mapgen", ".gd"):
		seen.append(path.get_file())
	for needed: String in [
		"MapGen.gd",
		"MapNoise.gd",
		"MapSym.gd",
		"MapBudget.gd",
		"MapSpec.gd",
		"MapLandforms.gd",
		"MapRamps.gd",
		"MapFeatures.gd",
		"MapCheck.gd",
		"MapOutline.gd"
	]:
		assert_array(seen).contains([needed])
	assert_int(FileScan.list_files("res://data/mapgen", ".tres").size()).is_equal(4)


func test_a_change_to_the_generator_or_its_presets_bumps_the_version() -> void:
	assert_int(MapGen.VERSION).is_equal(PINNED_VERSION)
	var digest: String = _digest()
	(
		assert_bool(digest == PINNED_DIGEST)
		. override_failure_message(BUMP_NOTE + " Digest now: " + digest)
		. is_true()
	)
