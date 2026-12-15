class_name MapSelectText
extends RefCounted
## The English table of the map select (the pattern of `MainMenuText`). Button words are upper
## case.

const TITLE: StringName = &"MAPSEL_TITLE"
const CAP_SIDE: StringName = &"MAPSEL_CAP_SIDE"
const CAP_MAP: StringName = &"MAPSEL_CAP_MAP"
const CAP_LEVEL: StringName = &"MAPSEL_CAP_LEVEL"
## The help line under a picker's title (NS13b, Michael approved the words, 2026-12-08).
const HELP_SIDE: StringName = &"MAPSEL_HELP_SIDE"
const HELP_MAP: StringName = &"MAPSEL_HELP_MAP"
const HELP_LEVEL: StringName = &"MAPSEL_HELP_LEVEL"
const SUMMARY: StringName = &"MAPSEL_SUMMARY"
## The summary of a generated map: side, landscape, size, level (P698).
const SUMMARY_SIZED: StringName = &"MAPSEL_SUMMARY_SIZED"
## The map code with its size, in one column (plan row 180a, Michael's (b), 2026-12-15): the code,
## then the size word ("K56-0000-16JDW · MEDIUM").
const CODE_SIZED: StringName = &"MAPSEL_CODE_SIZED"
## The MAP picker's size row (P698): its word and the three sizes.
const CAP_SIZE: StringName = &"MAPSEL_CAP_SIZE"
const SIZE_SMALL: StringName = &"MAPSEL_SIZE_SMALL"
const SIZE_MEDIUM: StringName = &"MAPSEL_SIZE_MEDIUM"
const SIZE_LARGE: StringName = &"MAPSEL_SIZE_LARGE"
const LOCK_NOTE: StringName = &"MAPSEL_LOCK_NOTE"
const START: StringName = &"MAPSEL_START"
## The button under the map's picture that draws a fresh map seed (P698).
## Translator note: a short button word; the map code stands beside it.
const NEW_MAP: StringName = &"MAPSEL_NEW_MAP"
## Shared with the result screen's Play again: shown while the next match is prepared.
## Translator note: keep it about as short as PLAY AGAIN; a longer text is trimmed with "…".
const STARTING: StringName = &"MAPSEL_STARTING"
const SIDE_FOSSIL: StringName = &"MAPSEL_SIDE_FOSSIL"
const SIDE_RENEW: StringName = &"MAPSEL_SIDE_RENEW"
const EASY: StringName = &"MAPSEL_EASY"
const NORMAL: StringName = &"MAPSEL_NORMAL"
const HARD: StringName = &"MAPSEL_HARD"
## The info line of a picker tile (NS13b); all of it is approved copy (Michael, 2026-12-08).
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
	HELP_SIDE: "Select side",
	HELP_MAP: "Select map",
	HELP_LEVEL: "Select level",
	# A no-break space before each "·", so a wrapped line never starts with the dot.
	SUMMARY: "%s\u00a0· %s\u00a0· %s",
	SUMMARY_SIZED: "%s\u00a0· %s\u00a0· %s\u00a0· %s",
	CODE_SIZED: "%s\u00a0· %s",
	CAP_SIZE: "SIZE",
	SIZE_SMALL: "SMALL",
	SIZE_MEDIUM: "MEDIUM",
	SIZE_LARGE: "LARGE",
	LOCK_NOTE: "RANK %d",
	START: "START BATTLE",
	NEW_MAP: "NEW MAP",
	STARTING: "STARTING…",
	SIDE_FOSSIL: "IRONWARD",
	SIDE_RENEW: "FACET",
	EASY: "EASY",
	NORMAL: "NORMAL",
	HARD: "HARD",
	PITCH_FOSSIL: "Oil, steel and heavy armour. Slow to move, hard to break.",
	PITCH_RENEW: "Glass, wind and sun. Fast, precise and fragile.",
	INFO_KESTREL: "Open ground, scattered woods.",
	INFO_HERON: "A river, bridges and fords.",
	INFO_CURLEW: "Plateaus, ramps and cliffs.",
	INFO_EASY: "Slow, small waves.",
	INFO_NORMAL: "Scouts, mixed armies.",
	INFO_HARD: "Sharp unit control.",
}

## The help key of each stepper (`MapSelect`'s keys).
const HELP: Dictionary[StringName, StringName] = {
	&"side": HELP_SIDE, &"map": HELP_MAP, &"level": HELP_LEVEL
}
## The id (a side, map or level) to its info key.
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


## The info line of `id`.
static func info(id: StringName) -> String:
	return TranslationServer.translate(INFO.get(id, &""))
