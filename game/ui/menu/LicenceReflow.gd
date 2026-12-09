class_name LicenceReflow
extends RefCounted
## Display-only reflow of a licence text (plan row NS18). The source texts keep the hard line breaks
## of an 80-column file, which on a phone leave one-word lines ("copy", "all"). The stored text
## stays verbatim; the screen shows `for_display(text)`, computed once per open.
##
## Paragraphs are split by blank lines (kept as they are). Inside a paragraph the single newlines
## become one space and the continuation lines lose their indentation. A line keeps its own break
## (it starts a new line) when it is
## - a list item (`1.`, `1.5.`, `3)`, `a.`, `iv.`, `(a)`, `(iv)`, `-`, `*`, `•`),
##   first-line indentation kept;
## - a `Files:`, `Copyright:` or `Licence:` record line, or a `Copyright (c)` / `Copyright 2009`
##   notice line;
## - a Markdown heading (`#`), a ruler (no letter or digit: `=====`, `-----`), a `---- Title ----`
##   line, a centred line (indented 12 or more), or the first line of a paragraph written in
##   capitals (`PREAMBLE`): each of these also ends its line, so the text after it starts afresh;
## - any line of a paragraph of two or more lines that are all short (45 characters or less) and
##   that does not open with a list item: a title or address block such as Apache's "Apache License
##   / Version 2.0, ... / http://...".
## No shipped text holds a fully indented code block, so there is no rule for one.

const CENTRED_INDENT: int = 12  ## A line indented this far is a centred title (Apache's header).
const HEADING_CHARS: int = 40  ## The longest all-capitals line that counts as a heading.
const SHORT_BLOCK_CHARS: int = 45  ## A paragraph of lines all this short keeps its breaks.
const TAB_WIDTH: int = 4

const ITEM_PATTERN: String = (
	"^\\s*(\\d+(\\.\\d+)*[.)]|[a-z]\\.|[A-Z]\\.|[ivxlcdm]{2,4}\\."
	+ "|\\([0-9A-Za-z]{1,4}\\)|[-*•])\\s+\\S"
)

static var _item: RegEx = RegEx.create_from_string(ITEM_PATTERN)
static var _record: RegEx = RegEx.create_from_string(
	"^\\s*((Files|Copyright|Licen[cs]e):|Copyright\\s*(\\(c\\)|©|\\d))"
)
static var _ruler: RegEx = RegEx.create_from_string("^\\s*[^\\p{L}\\p{N}\\s]+\\s*$")
static var _titled_rule: RegEx = RegEx.create_from_string("^\\s*-{3,}\\s.*\\s-{3,}\\s*$")


## `text` with its source line breaks inside paragraphs joined, as the rules above say.
static func for_display(text: String) -> String:
	var lines: PackedStringArray = text.replace("\r\n", "\n").split("\n")
	var out: PackedStringArray = []
	var current: String = ""
	var open: bool = false  # A line is being built in `current`.
	var first: bool = true  # The next line is the first of its paragraph.
	var after_alone: bool = false  # The line before stood alone.
	var short_block: bool = false  # The paragraph on show is a title or address block.
	for index: int in lines.size():
		var line: String = lines[index].rstrip(" \t")
		if line.strip_edges().is_empty():
			if open:
				out.append(current)
			out.append("")
			open = false
			first = true
			after_alone = false
			continue
		if first:
			short_block = _is_short_block(lines, index)
		var alone: bool = short_block or _stands_alone(line, first)
		if open and not alone and not after_alone and not _starts_line(line):
			current += " " + line.strip_edges()
		else:
			if open:
				out.append(current)
			current = line
			open = true
		after_alone = alone
		first = false
	if open:
		out.append(current)
	return "\n".join(out)


## Whether the paragraph starting at `start` has two or more lines, every one short
## (`SHORT_BLOCK_CHARS`), and does not open with a list item: a title block ("Apache License",
## "Version 2.0, ...", an address), not wrapped prose, whose lines run up to the source's width.
static func _is_short_block(lines: PackedStringArray, start: int) -> bool:
	if _item.search(lines[start]) != null:
		return false  # A short item and its tail ("iv. a notice ..." / "warranties;") is prose.
	var count: int = 0
	for index: int in range(start, lines.size()):
		var words: String = lines[index].strip_edges()
		if words.is_empty():
			break
		if words.length() > SHORT_BLOCK_CHARS:
			return false
		count += 1
	return count >= 2


## Whether `line` keeps its own break before it (not the ones that also end their line).
static func _starts_line(line: String) -> bool:
	return _item.search(line) != null or _record.search(line) != null


## Whether `line` is a heading-like line that is alone on its line.
static func _stands_alone(line: String, first_of_paragraph: bool) -> bool:
	if _indent(line) >= CENTRED_INDENT or line.strip_edges().begins_with("#"):
		return true
	if _ruler.search(line) != null or _titled_rule.search(line) != null:
		return true
	var words: String = line.strip_edges()
	if not first_of_paragraph or words.length() > HEADING_CHARS:
		return false
	return words == words.to_upper() and words != words.to_lower() and not words[-1] in ".,;:"


static func _indent(line: String) -> int:
	var width: int = 0
	for index: int in line.length():
		var code: String = line[index]
		if code == " ":
			width += 1
		elif code == "\t":
			width += TAB_WIDTH
		else:
			break
	return width
