extends GdUnitTestSuite
## Plan P623 (ADR 0051 section 4, 5): every CREDITS row marked AI-made carries the Figma link and
## frame, the feature, the date, a short prompt, the hand edits and "screened: ...", and
## assets/LICENSE.md excludes the marked files. ADR 0057 section 5 adds the ElevenLabs voice rows:
## the file under assets/audio/voice/, the fixed author and source, and in the notes the voice, its
## id, the model, the settings, the format, the date, the plan, the line text, the edits and
## "screened: ...". No row is AI-made today, so both checkers are also run on crafted rows.

const CREDITS: String = "res://assets/CREDITS.md"
const LICENCE: String = "res://assets/LICENSE.md"
const MARK: String = "AI-made with Figma AI, no copyright claimed by AppCode ApS"
const VOICE_MARK: String = (
	"AI-made with ElevenLabs (paid plan, commercial licence),"
	+ " no copyright claimed by AppCode ApS"
)
const VOICE_AUTHOR: String = "ElevenLabs text to speech, directed by AppCode ApS"
const VOICE_SOURCE: String = "ElevenLabs API (text to speech), account of AppCode ApS"
const VOICE_LABELS: Array[String] = [
	"voice:", "voice id:", "model:", "settings:", "format:", "plan:", "text:", "edits:"
]
const VOICE_NOTES: String = (
	"Voice: Steady (Voice Design: a calm, low, steady adult voice). Voice id: abc123. "
	+ "Model: eleven_model. Settings: stability 0.5. Format: pcm_22050. Date: 2026-12-01. "
	+ "Plan: starter. Text: Fixture line. Edits: trim, fades 2/30 ms, normalise -1 dBFS. "
	+ "Screened: no match to another game's lines (lead, 2026-12-01)"
)
## ADR 0058 section 9: the marking of an ElevenLabs Music file. Its row is checked by
## tests/project/test_audio_assets.gd (source and release gate), not by the checkers here.
const MUSIC_MARK: String = (
	"AI-made with ElevenLabs Music (paid plan, commercial licence),"
	+ " no copyright claimed by AppCode ApS"
)

const GOOD_NOTES: String = (
	"Feature: Make image. Date: 2026-11-24. Prompt: a misty ridge at dawn. "
	+ "Hand edits: cropped and graded. Screened: no resemblance to an existing game"
)
const GOOD_SOURCE: String = "https://www.figma.com/design/AbC123/rts (frame Menu backdrop)"


func test_every_ai_made_row_in_credits_is_complete() -> void:
	var rows: Array[PackedStringArray] = _rows(FileAccess.get_file_as_string(CREDITS))
	for row: PackedStringArray in rows:
		if _is_ai(row):
			var problems: Array[String] = _problems(row)
			assert_array(problems).override_failure_message(row[0]).is_empty()


func test_the_licence_excludes_the_marked_files() -> void:
	var text: String = FileAccess.get_file_as_string(LICENCE)
	assert_bool(text.contains(MARK)).is_true()
	assert_bool(text.contains("outside this notice")).is_true()
	# ADR 0057 section 5: assets/LICENSE.md gains the ElevenLabs marking with the first voice row.
	for row: PackedStringArray in _rows(FileAccess.get_file_as_string(CREDITS)):
		if row[3].strip_edges() == VOICE_MARK:
			assert_bool(text.contains(VOICE_MARK)).override_failure_message(row[0]).is_true()
		if row[3].strip_edges() == MUSIC_MARK:
			assert_bool(text.contains(MUSIC_MARK)).override_failure_message(row[0]).is_true()


func test_no_row_mentions_ai_without_the_exact_marking() -> void:
	for row: PackedStringArray in _rows(FileAccess.get_file_as_string(CREDITS)):
		var lowered: String = row[3].to_lower()
		if lowered.contains("elevenlabs"):
			var mark: String = row[3].strip_edges()
			(
				assert_bool(mark == VOICE_MARK or mark == MUSIC_MARK)
				. override_failure_message(row[0])
				. is_true()
			)
		elif lowered.contains("ai-made") or lowered.contains("figma ai"):
			assert_str(row[3].strip_edges()).override_failure_message(row[0]).is_equal(MARK)


func test_the_checker_accepts_a_good_row() -> void:
	assert_array(_problems(_row(GOOD_SOURCE, GOOD_NOTES))).is_empty()


func test_the_checker_rejects_a_row_missing_each_field() -> void:
	var cases: Dictionary = {
		"figma link": _row("frame Menu backdrop", GOOD_NOTES),
		"frame": _row("https://www.figma.com/design/AbC123/rts", GOOD_NOTES),
		"feature": _row(GOOD_SOURCE, GOOD_NOTES.replace("Feature: Make image. ", "")),
		"date": _row(GOOD_SOURCE, GOOD_NOTES.replace("Date: 2026-11-24. ", "")),
		"prompt": _row(GOOD_SOURCE, GOOD_NOTES.replace("Prompt: a misty ridge at dawn. ", "")),
		"hand edits": _row(GOOD_SOURCE, GOOD_NOTES.replace("Hand edits: cropped and graded. ", "")),
		"screened":
		_row(GOOD_SOURCE, GOOD_NOTES.replace("Screened: no resemblance to an existing game", "")),
	}
	for key: String in cases:
		var row: PackedStringArray = cases[key]
		assert_bool(_is_ai(row)).is_true()
		assert_array(_problems(row)).override_failure_message(key).is_not_empty()


func test_the_checker_rejects_an_empty_screen_and_a_row_without_a_path() -> void:
	var empty_screen: PackedStringArray = _row(
		GOOD_SOURCE, GOOD_NOTES.replace("no resemblance to an existing game", "")
	)
	assert_array(_problems(empty_screen)).is_not_empty()
	var no_path: PackedStringArray = _row(GOOD_SOURCE, GOOD_NOTES)
	no_path[0] = "the menu backdrop"
	assert_array(_problems(no_path)).is_not_empty()


func test_the_voice_checker_accepts_a_good_row_and_rejects_each_gap() -> void:
	assert_array(_problems(_voice_row(VOICE_NOTES))).is_empty()
	for label: String in VOICE_LABELS + ["date:", "screened:"]:
		var start: int = VOICE_NOTES.to_lower().find(label)
		var stop: int = VOICE_NOTES.find(". ", start)
		var cut: String = VOICE_NOTES.substr(0, start) + VOICE_NOTES.substr(stop + 2)
		if stop < 0:
			cut = VOICE_NOTES.substr(0, start)
		assert_array(_problems(_voice_row(cut))).override_failure_message(label).is_not_empty()
	var elsewhere: PackedStringArray = _voice_row(VOICE_NOTES)
	elsewhere[0] = "`assets/audio/sfx/ui/order_1.wav`"
	assert_array(_problems(elsewhere)).is_not_empty()
	var other_author: PackedStringArray = _voice_row(VOICE_NOTES)
	other_author[1] = "Someone"
	assert_array(_problems(other_author)).is_not_empty()
	var figma_on_voice: PackedStringArray = _row(GOOD_SOURCE, GOOD_NOTES)
	figma_on_voice[0] = "`assets/audio/voice/fossil/ack.wav`"
	assert_array(_problems(figma_on_voice)).is_not_empty()


func _voice_row(notes: String) -> PackedStringArray:
	return PackedStringArray(
		["`assets/audio/voice/fossil/ack.wav`", VOICE_AUTHOR, VOICE_SOURCE, VOICE_MARK, notes]
	)


func _row(source: String, notes: String) -> PackedStringArray:
	return PackedStringArray(["`assets/art/menu/backdrop.png`", "Figma AI", source, MARK, notes])


func _is_ai(row: PackedStringArray) -> bool:
	return row.size() >= 5 and row[3].contains("AI-made") and row[3].strip_edges() != MUSIC_MARK


## Problems of one AI-made row; empty when it is complete.
func _problems(row: PackedStringArray) -> Array[String]:
	if row[3].strip_edges() == VOICE_MARK:
		return _voice_problems(row)
	var found: Array[String] = []
	if row[0].contains("`assets/audio/"):
		found.append("Figma AI marking on an audio file")
	if row[3].strip_edges() != MARK:
		found.append("licence column is not the exact marking")
	if not row[0].contains("`assets/"):
		found.append("no assets/ path in backticks")
	var source: String = row[2]
	if not source.contains("figma.com/"):
		found.append("no Figma link")
	if not source.to_lower().contains("frame"):
		found.append("no frame")
	var notes: String = row[4].to_lower()
	for label: String in ["feature:", "prompt:", "hand edits:"]:
		if not notes.contains(label + " ") or notes.contains(label + " ."):
			found.append("no " + label)
	var date: RegEx = RegEx.create_from_string("date: \\d{4}-\\d{2}-\\d{2}")
	if date.search(notes) == null:
		found.append("no date")
	var screen: RegEx = RegEx.create_from_string("screened: \\S")
	if screen.search(notes) == null:
		found.append("no screened:")
	return found


## Problems of one ElevenLabs voice row (ADR 0057 section 5); empty when it is complete.
func _voice_problems(row: PackedStringArray) -> Array[String]:
	var found: Array[String] = []
	if not row[0].begins_with("`assets/audio/voice/"):
		found.append("not a file under assets/audio/voice/ in backticks")
	if row[1].strip_edges() != VOICE_AUTHOR:
		found.append("author is not '%s'" % VOICE_AUTHOR)
	if row[2].strip_edges() != VOICE_SOURCE:
		found.append("source is not '%s'" % VOICE_SOURCE)
	var notes: String = row[4].to_lower()
	for label: String in VOICE_LABELS:
		var field: RegEx = RegEx.create_from_string("(^|\\. )" + label + " [^.\\s]")
		if field.search(notes) == null:
			found.append("no " + label)
	if RegEx.create_from_string("date: \\d{4}-\\d{2}-\\d{2}").search(notes) == null:
		found.append("no date")
	if RegEx.create_from_string("screened: \\S").search(notes) == null:
		found.append("no screened:")
	return found


## Table rows with five cells; the header and rule rows are skipped by their content.
func _rows(text: String) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	for line: String in text.split("\n"):
		if not line.begins_with("| "):
			continue
		var cells: PackedStringArray = PackedStringArray()
		for cell: String in line.trim_prefix("| ").trim_suffix(" |").split(" | "):
			cells.append(cell)
		if cells.size() >= 5 and cells[0] != "File or folder" and not cells[0].begins_with("---"):
			rows.append(cells)
	return rows
