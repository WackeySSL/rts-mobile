extends GdUnitTestSuite
## The deny-list screen of the voice lines (ADR 0057 section 4 and Amendment 1, A3; plan
## 2026-11-30-commander-voice section 5): each rule of `tools/voicegen/screen/denylist.json`
## refuses its fixture, whatever the case, punctuation or contraction; every shipped line and every
## candidate line of the plan passes; and every commander stream the game ships has a manifest entry
## of kind `commander` whose text passes.

const LineScreen: GDScript = preload("res://tools/voicegen/LineScreen.gd")
const VoiceLines: GDScript = preload("res://tools/voicegen/VoiceLines.gd")
const SHIPPED_LINES: String = "res://tools/voicegen/lines"
const MANIFEST: String = "res://tools/voicegen/manifest.json"
const COMMANDER_SETS: Array[String] = [
	"res://data/audio/commander_fossil.tres", "res://data/audio/commander_renew.tres"
]
## The plan's section 5 candidates (both sides): none is shipped yet, all must pass.
const CANDIDATES: Array[String] = [
	"Yard's on it.",
	"Laying the footings.",
	"Crew's started the frame.",
	"Fabrication begun.",
	"Printing the frame.",
	"Structure in the works.",
	"Shop floor's rolling.",
	"Putting one together.",
	"On the line, Commander.",
	"Assembly queued.",
	"Fitting one out now.",
	"Into assembly.",
	"Engineers are on it.",
	"Drawing boards out.",
	"Study under way.",
	"Running the models.",
	"Frame's done. Where d'you want it?",
	"Structure's waiting on a spot.",
	"Ready to set down, Commander.",
	"Fabrication finished. Pick a site.",
	"Awaiting a site.",
	"Frame printed. Mark the ground.",
	"Bolted down.",
	"She's standing.",
	"Set in concrete.",
	"Site locked.",
	"Structure seated.",
	"Anchored and live.",
	"Fresh crew rolling out.",
	"One more for the line.",
	"Fresh unit in the field.",
	"Another one on the grid.",
	"Two more out the door.",
	"Three out the door.",
	"A full batch out the door.",
	"Two new in the field.",
	"Three new in the field.",
	"A new wave in the field.",
	"Coffers are dry.",
	"Can't pay for that one.",
	"Till's empty, Commander.",
	"Credit short.",
	"Budget won't stretch.",
	"We can't fund that.",
	"The turbines can't keep up.",
	"Power's running thin.",
	"Generators are straining.",
	"Grid's overdrawn.",
	"Demand over output.",
	"Draw is past the grid.",
	"They're hitting the yard!",
	"Shots on our works!",
	"Trouble at home, Commander!",
	"Hostile fire on our structures.",
	"Our structures are taking fire.",
	"Contact at the home grid.",
	"Crews taking fire!",
	"A crew's in trouble out there.",
	"Field units taking fire.",
	"Contact on a field unit.",
	"That one's rubble.",
	"They flattened one of ours.",
	"Down to the slab.",
	"One of our structures fell.",
	"Structure down.",
	"We're a structure short.",
	"Engineers came through.",
	"New kit's on the books.",
	"The drawings paid off.",
	"Study finished.",
	"Findings applied.",
	"Results in, Commander.",
	"The big one's primed.",
	"Strike's loaded. Your call.",
	"Charge is set, Commander.",
	"Strike charged.",
	"Full charge. Awaiting your mark.",
	"Charge peaked. Your call.",
]


func _list() -> Dictionary:
	return LineScreen.load_list()


func test_the_list_is_the_plans_and_holds_plain_fragments_only() -> void:
	var list: Dictionary = _list()
	assert_int(list["lines"].size()).is_equal(9)
	assert_int(list["words"].size()).is_equal(6)
	assert_int(list["pairs"].size()).is_equal(24)
	var plain: RegEx = RegEx.create_from_string("^[a-z]+( [a-z]+)*$")
	for entry: Variant in list["lines"] + list["words"]:
		assert_object(plain.search(str(entry))).override_failure_message(str(entry)).is_not_null()
	for pair: Variant in list["pairs"]:
		assert_int((pair as Array).size()).is_equal(2)
		for word: Variant in pair:
			assert_object(plain.search(str(word))).is_not_null()


func test_each_rule_refuses_its_fixture() -> void:
	var list: Dictionary = _list()
	for banned: Variant in list["lines"]:
		var line: String = str(banned).to_upper() + "!"
		assert_array(LineScreen.problems(line, list)).override_failure_message(line).is_not_empty()
	for banned: Variant in list["words"]:
		var line: String = "We have %s here." % banned
		assert_array(LineScreen.problems(line, list)).override_failure_message(line).is_not_empty()
	for pair: Variant in list["pairs"]:
		var line: String = "%s, then %s." % [pair[1], pair[0]]  # Either order.
		assert_array(LineScreen.problems(line, list)).override_failure_message(line).is_not_empty()


func test_the_text_is_normalised_before_the_rules() -> void:
	var list: Dictionary = _list()
	assert_str(LineScreen.normalise("Can't  DEPLOY, here!")).is_equal("cannot deploy here")
	assert_str(LineScreen.normalise("We don’t know.")).is_equal("we do not know")
	assert_array(LineScreen.problems("Can't deploy there.", list)).is_not_empty()
	assert_array(LineScreen.problems("We don't have enough.", list)).is_not_empty()
	assert_array(LineScreen.problems("Unit... ready?", list)).is_not_empty()
	# A word inside another word is not that word.
	assert_array(LineScreen.problems("Rebuilding now.", list)).is_empty()
	assert_array(LineScreen.problems("Building", list)).is_not_empty()
	assert_array(LineScreen.problems("Building more.", list)).is_empty()


func test_every_shipped_line_and_every_plan_candidate_passes() -> void:
	var list: Dictionary = _list()
	var shipped: Dictionary = VoiceLines.load_dir(SHIPPED_LINES)
	assert_array(shipped["problems"]).is_empty()
	var seen: int = 0
	var refused: Array[String] = []
	for file: Dictionary in shipped["files"]:
		for line: Dictionary in file["lines"]:
			seen += 1
			for found: String in LineScreen.problems(str(line["text"]), list):
				refused.append("%s: %s" % [line["id"], found])
	assert_int(seen).is_greater(0)
	for text: String in CANDIDATES:
		for found: String in LineScreen.problems(text, list):
			refused.append("%s: %s" % [text, found])
	assert_array(refused).override_failure_message("\n".join(refused)).is_empty()


func test_every_shipped_commander_stream_has_a_screened_commander_entry() -> void:
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["entries"]
	var by_file: Dictionary = {}
	for key: String in entries:
		by_file["res://" + str(entries[key].get("shipped", ""))] = entries[key]
	var missing: Array[String] = []
	for path: String in COMMANDER_SETS:
		var lines: CommanderLineSet = load(path) as CommanderLineSet
		assert_object(lines).override_failure_message(path).is_not_null()
		for list: CommanderLineList in lines.lists:
			for stream: AudioStream in list.streams:
				var entry: Variant = by_file.get(stream.resource_path)
				if not entry is Dictionary or str(entry.get("kind")) != "commander":
					missing.append("%s: no commander entry" % stream.resource_path)
				elif str(entry.get("event")) != String(list.event):
					missing.append("%s: event %s" % [stream.resource_path, entry.get("event")])
				elif not LineScreen.problems(str(entry.get("text")), _list()).is_empty():
					missing.append("%s: refused by the screen" % stream.resource_path)
	assert_array(missing).override_failure_message("\n".join(missing)).is_empty()
