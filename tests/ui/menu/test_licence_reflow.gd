extends GdUnitTestSuite
## `LicenceReflow` (plan row NS18): the display-only reflow of a licence text. The rules on small
## strings, then every shipped text of the catalog: no word lost, added or changed, and no line of
## one word that came from a source hard break. The orphan check is on the reflowed string (the
## rendered line breaks depend on the font and the width, and a natural wrap is not a source break).

## A source line longer than this is a line of wrapped prose, not a title or a name.
const PROSE_CHARS: int = 45
const LONG: String = "Permission is hereby granted, free of charge, to any person obtaining"


## Every entry the catalog can show, the Android and kernel rows included.
func _entries() -> Array[LicenceEntry]:
	var catalog: LicenceCatalog = LicenceCatalog.new()
	catalog.android = true
	catalog.kernels = true
	return catalog.build()


func _split_words(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for word: String in text.replace("\t", " ").replace("\n", " ").replace("\r", " ").split(" "):
		if not word.is_empty():
			out.append(word)
	return out


func test_a_paragraph_is_joined_and_continuation_indent_dropped() -> void:
	var text: String = LONG + "\n  a copy of this software\n and its files."
	assert_str(LicenceReflow.for_display(text)).is_equal(
		LONG + " a copy of this software and its files."
	)


func test_blank_lines_are_kept() -> void:
	var text: String = LONG + "\nthree\n\n" + LONG + "\nfive\n\n\nsix\n"
	var want: String = LONG + " three\n\n" + LONG + " five\n\n\nsix\n"
	assert_str(LicenceReflow.for_display(text)).is_equal(want)


func test_crlf_counts_as_lf() -> void:
	assert_str(LicenceReflow.for_display(LONG + "\r\nb\r\n\r\nc")).is_equal(LONG + " b\n\nc")


func test_list_items_keep_their_break_and_first_line_indent() -> void:
	var text: String = (
		LONG
		+ "\ncontinues\n    1. First thing\n      goes on\n    2. Second\n"
		+ "      (a) Sub item\n          wraps\n  - dash\n* star\n• dot\n(iv) roman\niv. letters\n"
		+ '1.5. "Name"\nmeans'
	)
	var want: String = (
		LONG
		+ " continues\n    1. First thing goes on\n    2. Second\n"
		+ "      (a) Sub item wraps\n  - dash\n* star\n• dot\n(iv) roman\niv. letters\n"
		+ '1.5. "Name" means'
	)
	assert_str(LicenceReflow.for_display(text)).is_equal(want)


func test_a_heading_and_rulers_stand_alone() -> void:
	var text: String = "# Title\n" + LONG + "\nbody two\n=====\nAfter the ruler is " + LONG + "\n"
	assert_str(LicenceReflow.for_display(text)).is_equal(
		"# Title\n" + LONG + " body two\n=====\nAfter the ruler is " + LONG + "\n"
	)


func test_centred_title_lines_and_capital_headings_stand_alone() -> void:
	var title: String = "                  Apache License\n            Version 2.0, 2004\n"
	assert_str(LicenceReflow.for_display(title + LONG + "\nmore")).is_equal(title + LONG + " more")
	assert_str(LicenceReflow.for_display("PREAMBLE\n" + LONG + "\nof it\n")).is_equal(
		"PREAMBLE\n" + LONG + " of it\n"
	)
	# A wrapped capitals line inside a paragraph is not a heading.
	var caps: String = 'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY\nOF ANY KIND, EXPRESS OR.'
	assert_str(LicenceReflow.for_display(caps)).is_equal(caps.replace("\n", " "))


func test_a_block_of_short_lines_keeps_its_breaks() -> void:
	var block: String = "Apache License\nVersion 2.0, January 2004\nhttp://www.apache.org/licenses/"
	assert_str(LicenceReflow.for_display(block + "\n\n" + LONG)).is_equal(block + "\n\n" + LONG)
	# A short item and its tail is prose, not a title block.
	assert_str(LicenceReflow.for_display("iv. a notice that refers to\nwarranties;")).is_equal(
		"iv. a notice that refers to warranties;"
	)


func test_record_lines_keep_their_break() -> void:
	var text: String = "Name\nFiles: a, b\nCopyright: X\nLicence: MIT\n\n"
	text += "Copyright (c) 2016 A\nCopyright (c) 2017 B"
	assert_str(LicenceReflow.for_display(text)).is_equal(text)


func test_every_shipped_text_keeps_its_words() -> void:
	var entries: Array[LicenceEntry] = _entries()
	assert_int(entries.size()).is_greater(10)
	for entry: LicenceEntry in entries:
		var shown: String = LicenceReflow.for_display(entry.text) if entry.reflow else entry.text
		assert_array(_split_words(shown)).override_failure_message(entry.title).is_equal(
			_split_words(entry.text)
		)


func test_the_credit_lines_are_not_reflowed() -> void:
	var found: bool = false
	for entry: LicenceEntry in _entries():
		if entry.title == "Asset credits (CC BY)":
			found = true
			assert_bool(entry.reflow).is_false()
		else:
			assert_bool(entry.reflow).override_failure_message(entry.title).is_true()
	assert_bool(found).is_true()


## A shown line of one word is allowed only when it is a source line of one word that is a title,
## a name, a ruler or a capitals heading, never the head or tail of a wrapped line of prose: its
## neighbours in the source are not prose lines (longer than PROSE_CHARS), unless it is a ruler or
## written in capitals.
func test_no_shown_line_is_a_one_word_orphan_of_a_source_break() -> void:
	var ruler: RegEx = RegEx.create_from_string("^[^\\p{L}\\p{N}\\s]+$")
	var record: RegEx = RegEx.create_from_string("^(Files|Copyright|Licen[cs]e):")
	for entry: LicenceEntry in _entries():
		if not entry.reflow:
			continue
		var source: PackedStringArray = entry.text.replace("\r\n", "\n").split("\n")
		var seen: Dictionary[String, bool] = {}
		for index: int in source.size():
			var word: String = source[index].strip_edges()
			if _split_words(word).size() != 1:
				continue
			var heading: bool = (
				ruler.search(word) != null or (word == word.to_upper() and word != word.to_lower())
			)
			var prose_by: bool = false
			for near: int in [index - 1, index + 1]:
				if near < 0 or near >= source.size():
					continue
				var other: String = source[near].strip_edges()
				if other.length() > PROSE_CHARS and record.search(other) == null:
					if ruler.search(other) == null:
						prose_by = true
			seen[word] = seen.get(word, false) or heading or not prose_by
		for line: String in LicenceReflow.for_display(entry.text).split("\n"):
			if _split_words(line).size() != 1:
				continue
			var word: String = line.strip_edges()
			var allowed: bool = seen.has(word) and seen[word]
			(
				assert_bool(allowed)
				. override_failure_message("%s: orphan '%s'" % [entry.title, word])
				. is_true()
			)
