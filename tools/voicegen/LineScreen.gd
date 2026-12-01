extends RefCounted
## The deny-list screen of every voice line (ADR 0057 section 4 and Amendment 1, A3; plan
## 2026-11-30-commander-voice section 5): a line's text, normalised (lower case, contractions
## written out, punctuation dropped), is refused when it equals a banned whole line, holds a banned
## word, or holds both words of a banned pair in any order. The list
## (`tools/voicegen/screen/denylist.json`) holds short generic fragments only and names no game.
## Tool code: never loaded by the game.

const DENYLIST: String = "res://tools/voicegen/screen/denylist.json"
## Contractions written out before the words are compared ("can't" -> "cannot").
const CONTRACTIONS: Dictionary[String, String] = {
	"can't": "cannot",
	"won't": "will not",
	"n't": " not",
	"'re": " are",
	"'ve": " have",
	"'ll": " will",
	"'d": " would",
	"'m": " am",
}


## The deny-list as {"lines": Array[String], "words": Array[String], "pairs": Array[Array]}.
static func load_list(path: String = DENYLIST) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {"lines": [], "words": [], "pairs": []}
	return parsed


## `text` in lower case, contractions written out, every character but a-z, 0-9 and space dropped,
## and single spaces.
static func normalise(text: String) -> String:
	var out: String = text.to_lower().replace("’", "'")
	for short: String in CONTRACTIONS:
		out = out.replace(short, CONTRACTIONS[short])
	out = RegEx.create_from_string("[^a-z0-9 ]+").sub(out, " ", true)
	return " ".join(out.split(" ", false))


## Why `text` is refused by `list`; empty when it passes.
static func problems(text: String, list: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var line: String = normalise(text)
	var words: PackedStringArray = line.split(" ", false)
	for banned: Variant in list.get("lines", []):
		if line == str(banned):
			found.append("the whole line '%s' is banned" % banned)
	for banned: Variant in list.get("words", []):
		if words.has(str(banned)):
			found.append("the word '%s' is banned" % banned)
	for pair: Variant in list.get("pairs", []):
		if pair is Array and pair.size() == 2 and words.has(str(pair[0])):
			if words.has(str(pair[1])):
				found.append("the pair '%s' + '%s' is banned" % [pair[0], pair[1]])
	return found
