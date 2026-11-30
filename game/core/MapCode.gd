class_name MapCode
extends RefCounted
## The short text of a generated map (ADR 0055 section 12), such as `C56-7KQ3-M9TXV`: the landscape
## type's letter and the size in tiles, then the map seed in Crockford base 32 (7 symbols, 0 to
## 2^31 - 1), the generator version (one symbol, 0 to 31) and a check symbol, grouped 3-4-5 for
## the eye. Parsing takes lower case, ignores hyphens and spaces, and reads the Crockford
## look-alikes (O as 0, I and L as 1). A code of another generator version parses: `MapGen.problems`
## refuses it when the map is made (REFUSE_VERSION). Pure and static; the preset of the type is read
## only to know the sizes it makes.

## Crockford's alphabet: no I, L, O or U.
const ALPHABET: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const SEED_MAX: int = 0x7FFFFFFF
const VERSION_MAX: int = 31
const SEED_SYMBOLS: int = 7
const SIZE_DIGITS: int = 2
const PRESET_PATH: String = "res://data/mapgen/%s.tres"
## The letter of each landscape type (the ids the catalog keeps).
const LETTERS: Dictionary[String, StringName] = {
	"K": &"kestrel_flats",
	"H": &"map_2",
	"C": &"map_3",
}
const _BITS: int = 5
const _MASK: int = 31
const _GROUPS: PackedInt32Array = [3, 7]


## The code of `spec`, or "" when it cannot be written: an unknown type, a size the type does not
## make, a seed or version out of range.
static func encode(spec: MapSpec) -> String:
	if spec == null or spec.map_seed < 0 or spec.map_seed > SEED_MAX:
		return ""
	if spec.version < 0 or spec.version > VERSION_MAX or not _size_ok(spec.type, spec.size):
		return ""
	var letter: String = ""
	for key: String in LETTERS:
		if LETTERS[key] == spec.type:
			letter = key
	var body: String = "%s%d" % [letter, spec.size]
	var seed_text: String = ""
	for place: int in SEED_SYMBOLS:
		seed_text = ALPHABET[(spec.map_seed >> (place * _BITS)) & _MASK] + seed_text
	body += seed_text + ALPHABET[spec.version]
	body += ALPHABET[_check(body)]
	var out: String = ""
	for at: int in body.length():
		if _GROUPS.has(at):
			out += "-"
		out += body[at]
	return out


## The spec `text` stands for, or null: a wrong length, a symbol outside the alphabet, a bad check
## symbol, an unknown type letter, a size the type does not make, a seed above 2^31 - 1.
static func decode(text: String) -> MapSpec:
	var body: String = text.to_upper().replace("-", "").replace(" ", "")
	body = body.replace("O", "0").replace("I", "1").replace("L", "1")
	if body.length() != 1 + SIZE_DIGITS + SEED_SYMBOLS + 2 or not LETTERS.has(body[0]):
		return null
	var digits: String = body.substr(1, SIZE_DIGITS)
	if not digits.is_valid_int() or digits.begins_with("-") or digits.begins_with("+"):
		return null
	for at: int in range(1 + SIZE_DIGITS, body.length()):
		if ALPHABET.find(body[at]) < 0:
			return null
	if ALPHABET[_check(body.left(body.length() - 1))] != body[body.length() - 1]:
		return null
	var map_seed: int = 0
	for at: int in range(1 + SIZE_DIGITS, 1 + SIZE_DIGITS + SEED_SYMBOLS):
		map_seed = (map_seed << _BITS) | ALPHABET.find(body[at])
	var type: StringName = LETTERS[body[0]]
	var size: int = digits.to_int()
	if map_seed > SEED_MAX or not _size_ok(type, size):
		return null
	return MapSpec.make(ALPHABET.find(body[body.length() - 2]), map_seed, type, size)


## The check symbol's value for `body` (every symbol before it): each symbol's value times an odd
## weight, summed, modulo 32, so any one wrong symbol is caught.
static func _check(body: String) -> int:
	var sum: int = 0
	for at: int in body.length():
		var value: int = ALPHABET.find(body[at])
		sum += value * (2 * at + 1)
	return sum & _MASK


static func _size_ok(type: StringName, size: int) -> bool:
	if not LETTERS.values().has(type) or size < 10 or size > 99:
		return false
	var path: String = PRESET_PATH % type
	if not ResourceLoader.exists(path):
		return false
	var preset: MapGenPresetDef = load(path) as MapGenPresetDef
	return preset != null and preset.sizes.has(size)
