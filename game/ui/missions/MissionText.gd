class_name MissionText
extends RefCounted
## The English words of the missions (ADR 0056 section 15; the pattern of `TutorialText`): the
## chapter titles and hooks, the mission titles and the two commanders, by the keys of
## `data/missions/text_en.tres` (`mission.<id>.title`, `mission.chapter.<n>.title` / `.hook`,
## `mission.commander.<side>.name` / `.persona`). P708 made the skeleton; P713 adds the briefings,
## objectives, messages and the `{type_id}` names.

const TEXT_PATH: String = "res://data/missions/text_en.tres"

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


## Adds the English table to the TranslationServer; a second call does nothing.
static func register() -> void:
	if _registered:
		return
	_registered = true
	var table: Translation = Translation.new()
	table.locale = "en"
	var words: Dictionary[StringName, String] = raw()
	for key: StringName in words:
		table.add_message(key, words[key])
	TranslationServer.add_translation(table)
