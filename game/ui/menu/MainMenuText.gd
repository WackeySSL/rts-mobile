class_name MainMenuText
extends RefCounted
## The English table of the main menu (ADR 0043 question 12; same pattern as `MenuText`). Button
## words are upper case because the theme's buttons have no case property.

const TITLE: StringName = &"MAIN_TITLE"
const TAGLINE: StringName = &"MAIN_TAGLINE"
const SIDE_FOSSIL: StringName = &"MAIN_SIDE_FOSSIL"
const SIDE_RENEW: StringName = &"MAIN_SIDE_RENEW"
const VS: StringName = &"MAIN_VS"
const CONTINUE: StringName = &"MAIN_CONTINUE"
const PLAY: StringName = &"MAIN_PLAY"
const MORE: StringName = &"MAIN_MORE"
const CREDITS: StringName = &"MAIN_CREDITS"
const MISSIONS_HINT: StringName = &"MAIN_MISSIONS_HINT"
const SKIRMISH_HINT: StringName = &"MAIN_SKIRMISH_HINT"
const TUTORIAL_HINT: StringName = &"MAIN_TUTORIAL_HINT"
const MISSIONS: StringName = &"MAIN_MISSIONS"
const SKIRMISH: StringName = &"MAIN_SKIRMISH"
const TUTORIAL: StringName = &"MAIN_TUTORIAL"
const HOW_TO_PLAY: StringName = &"MAIN_HOW_TO_PLAY"
const SETTINGS: StringName = &"MAIN_SETTINGS"
const RANK_ITEM: StringName = &"MAIN_RANK_ITEM"
const RANK_HINT: StringName = &"MAIN_RANK_HINT"
const RANK: StringName = &"MAIN_RANK"
const CARD: StringName = &"MAIN_CARD"
const NEXT: StringName = &"MAIN_NEXT"
const UNLOCK_MAP: StringName = &"MAIN_UNLOCK_MAP"
const UNLOCK_OPPONENT: StringName = &"MAIN_UNLOCK_OPPONENT"
const UNLOCK_DONE: StringName = &"MAIN_UNLOCK_DONE"
## Translator note: the first %d is the XP earned in this rank, the second the XP it takes.
const XP: StringName = &"MAIN_XP"
const XP_TOP: StringName = &"MAIN_XP_TOP"
const VERSION: StringName = &"MAIN_VERSION"
const COPYRIGHT: StringName = &"MAIN_COPYRIGHT"
const RESTORING: StringName = &"MAIN_RESTORING"
const RESTORE_CANCEL: StringName = &"MAIN_RESTORE_CANCEL"
const RESTORE_FAILED: StringName = &"MAIN_RESTORE_FAILED"
const FULL_SCREEN: StringName = &"MAIN_FULL_SCREEN"
const ADD_HOME: StringName = &"MAIN_ADD_HOME"
const ADD_HOME_HINT: StringName = &"MAIN_ADD_HOME_HINT"

const ENGLISH: Dictionary[StringName, String] = {
	TITLE: "TREADLINE",
	TAGLINE: "Oil and gas against wind and sun. Choose your side.",
	SIDE_FOSSIL: "IRONWARD",
	SIDE_RENEW: "FACET",
	VS: "vs",
	CONTINUE: "CONTINUE",
	PLAY: "PLAY",
	MORE: "MORE",
	CREDITS: "CREDITS & LICENCES",
	MISSIONS_HINT: "%d / %d done",
	SKIRMISH_HINT: "You against the computer",
	TUTORIAL_HINT: "%d lessons",
	MISSIONS: "MISSIONS",
	SKIRMISH: "SKIRMISH",
	TUTORIAL: "TUTORIAL",
	HOW_TO_PLAY: "HOW TO PLAY",
	SETTINGS: "SETTINGS",
	RANK_ITEM: "RANK",
	RANK_HINT: "RANK · %s",
	RANK: "RANK %d  %s",
	CARD: "COMMANDER",
	NEXT: "NEXT UNLOCK",
	UNLOCK_MAP: "%s at rank %d",
	UNLOCK_OPPONENT: "%s opponent at rank %d",
	UNLOCK_DONE: "Everything is open.",
	XP: "%d / %d XP",
	XP_TOP: "%d XP",
	VERSION: "v%s · © AppCode ApS",
	COPYRIGHT: "© AppCode ApS",
	RESTORING: "Restoring your match",
	RESTORE_CANCEL: "CANCEL",
	RESTORE_FAILED: "That match could not be restored. It has been discarded.",
	FULL_SCREEN: "FULL SCREEN",
	ADD_HOME: "ADD TO HOME SCREEN",
	ADD_HOME_HINT: "Tap Share, then Add to Home Screen.",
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
