class_name MissionText
extends RefCounted
## The English words of the missions (ADR 0056 section 15; the pattern of `TutorialText`): the
## chapter titles and hooks, the mission titles and the two commanders, by the keys of
## `data/missions/text_en.tres` (`mission.<id>.title`, `mission.chapter.<n>.title` / `.hook`,
## `mission.commander.<side>.name` / `.persona`). P708 made the skeleton; the content rows add the
## briefings, objectives and messages. The words name a unit or building by `{type_id}`, which
## `register()` replaces with its display name (P714; `TutorialText`'s pass): the two factions'
## rosters, then the mission-only types in `UNITS_DIR`.

const TEXT_PATH: String = "res://data/missions/text_en.tres"
const UNITS_DIR: String = "res://data/missions/units"

static var _registered: bool = false


## The key of chapter `number`'s `part` (`title` or `hook`).
static func chapter_key(number: int, part: String) -> StringName:
	return StringName("mission.chapter.%d.%s" % [number, part])


## The words as the file holds them.
static func raw() -> Dictionary[StringName, String]:
	var table: Dictionary[StringName, String] = {}
	var def: TutorialTextDef = load(TEXT_PATH) as TutorialTextDef
	if def == null:
		push_warning("MissionText: %s did not load" % TEXT_PATH)
		return table
	for index: int in mini(def.keys.size(), def.words.size()):
		table[StringName(def.keys[index])] = def.words[index]
	return table


## The display name of every unit the missions can name, by type id: both factions' rosters (the
## first faction wins a clash) and the mission-only types.
static func names() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = TutorialText.names()
	if not DirAccess.dir_exists_absolute(UNITS_DIR):
		return found
	for file: String in ResourceLoader.list_directory(UNITS_DIR):
		var unit: UnitDef = (
			load(UNITS_DIR.path_join(file)) as UnitDef if file.ends_with(".tres") else null
		)
		if unit != null and not found.has(String(unit.type_id)):
			found[String(unit.type_id)] = unit.display_name
	return found


## The words with every `{type_id}` replaced by its display name; the card's `{0}` and `{1}`
## stay for `format`.
static func resolved() -> Dictionary[StringName, String]:
	return resolve(raw(), names())


## `table` with every `{id}` of `cards` replaced by its name.
static func resolve(
	table: Dictionary[StringName, String], cards: Dictionary[String, String]
) -> Dictionary[StringName, String]:
	var out: Dictionary[StringName, String] = {}
	for key: StringName in table:
		var text: String = table[key]
		for id: String in cards:
			text = text.replace("{%s}" % id, cards[id])
		out[key] = text
	return out


## Adds the English table to the TranslationServer; a second call does nothing.
static func register() -> void:
	if _registered:
		return
	_registered = true
	var table: Translation = Translation.new()
	table.locale = "en"
	var words: Dictionary[StringName, String] = resolved()
	for key: StringName in words:
		table.add_message(key, words[key])
	TranslationServer.add_translation(table)
