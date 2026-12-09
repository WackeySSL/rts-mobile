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
