class_name MapSelectText
extends RefCounted
## The English table of the map select (the pattern of `MainMenuText`). Button words are upper
## case.

const TITLE: StringName = &"MAPSEL_TITLE"
const CAP_SIDE: StringName = &"MAPSEL_CAP_SIDE"
const CAP_MAP: StringName = &"MAPSEL_CAP_MAP"
const CAP_LEVEL: StringName = &"MAPSEL_CAP_LEVEL"
const SUMMARY: StringName = &"MAPSEL_SUMMARY"
const LOCK_NOTE: StringName = &"MAPSEL_LOCK_NOTE"
const START: StringName = &"MAPSEL_START"
## Shared with the result screen's Play again: shown while the next match is prepared.
## Translator note: keep it about as short as PLAY AGAIN; a longer text is trimmed with "…".
const STARTING: StringName = &"MAPSEL_STARTING"
const SIDE_FOSSIL: StringName = &"MAPSEL_SIDE_FOSSIL"
const SIDE_RENEW: StringName = &"MAPSEL_SIDE_RENEW"
const EASY: StringName = &"MAPSEL_EASY"
const NORMAL: StringName = &"MAPSEL_NORMAL"
const HARD: StringName = &"MAPSEL_HARD"
## The info line of a picker tile (NS13b). The two side pitches are the approved copy NS13 took
## out, back again; the map and level lines are PLACEHOLDERS awaiting Michael, each shown with
## `PLACEHOLDER_MARK` in front until it is approved and leaves `PLACEHOLDERS`.
const PITCH_FOSSIL: StringName = &"MAPSEL_PITCH_FOSSIL"
const PITCH_RENEW: StringName = &"MAPSEL_PITCH_RENEW"
const INFO_KESTREL: StringName = &"MAPSEL_INFO_KESTREL"
const INFO_HERON: StringName = &"MAPSEL_INFO_HERON"
const INFO_CURLEW: StringName = &"MAPSEL_INFO_CURLEW"
const INFO_EASY: StringName = &"MAPSEL_INFO_EASY"
const INFO_NORMAL: StringName = &"MAPSEL_INFO_NORMAL"
const INFO_HARD: StringName = &"MAPSEL_INFO_HARD"

const ENGLISH: Dictionary[StringName, String] = {
	TITLE: "SKIRMISH",
	CAP_SIDE: "SIDE",
	CAP_MAP: "MAP",
	CAP_LEVEL: "LEVEL",
	SUMMARY: "%s · %s · %s",
	LOCK_NOTE: "RANK %d",
	START: "START BATTLE",
	STARTING: "STARTING…",
	SIDE_FOSSIL: "IRONWARD",
	SIDE_RENEW: "FACET",
	EASY: "EASY",
	NORMAL: "NORMAL",
	HARD: "HARD",
	PITCH_FOSSIL: "Oil, steel and heavy armour. Slow to move, hard to break.",
	PITCH_RENEW: "Glass, wind and sun. Fast, precise and fragile.",
	# PLACEHOLDER: awaiting Michael. Shortened from the map rows of HOW_TO_PLAY (menus-skirmish).
	INFO_KESTREL: "Open flats.",
	INFO_HERON: "River valley, two fords.",
	INFO_CURLEW: "Highland, three passes.",
	# PLACEHOLDER: awaiting Michael. From the AI difficulty lines of the GDD.
	INFO_EASY: "Slow, small waves.",
	INFO_NORMAL: "Scouts, mixed armies.",
	INFO_HARD: "Sharp unit control.",
}

## The id (a side, map or level) to its info key, and the keys that are still placeholders.
const INFO: Dictionary[StringName, StringName] = {
	&"fossil": PITCH_FOSSIL,
	&"renew": PITCH_RENEW,
	&"kestrel_flats": INFO_KESTREL,
	&"map_2": INFO_HERON,
	&"map_3": INFO_CURLEW,
	&"easy": INFO_EASY,
	&"normal": INFO_NORMAL,
	&"hard": INFO_HARD,
}
const PLACEHOLDERS: Array[StringName] = [
	INFO_KESTREL, INFO_HERON, INFO_CURLEW, INFO_EASY, INFO_NORMAL, INFO_HARD
]
const PLACEHOLDER_MARK: String = "[TBD] "

static var _registered: bool = false


static func register() -> void:
	if _registered:
		return
	_registered = true
	var table: Translation = Translation.new()
	table.locale = "en"
	for key: StringName in ENGLISH:
		table.add_message(key, ENGLISH[key])
	TranslationServer.add_translation(table)


## The info line of `id`: its text, with `PLACEHOLDER_MARK` in front while it is a placeholder.
static func info(id: StringName) -> String:
	var key: StringName = INFO.get(id, &"")
	var text: String = TranslationServer.translate(key)
	return PLACEHOLDER_MARK + text if PLACEHOLDERS.has(key) else text
