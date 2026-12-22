class_name ResultText
extends RefCounted
## The English table of the result screen (the pattern of `MapSelectText`). Button words and
## titles are upper case here. Values come in through `%` placeholders; no number lives here.

const VICTORY: StringName = &"RESULT_VICTORY"
const DEFEAT: StringName = &"RESULT_DEFEAT"
const DRAW: StringName = &"RESULT_DRAW"
const PLAY_AGAIN: StringName = &"RESULT_PLAY_AGAIN"
const BACK: StringName = &"RESULT_BACK"
const RANK_UP: StringName = &"RESULT_RANK_UP"
## Translator note: %d minutes, then %02d seconds (two digits), as in "Match time 3:07".
const MATCH_TIME: StringName = &"RESULT_MATCH_TIME"
const YOU: StringName = &"RESULT_YOU"
const ENEMY: StringName = &"RESULT_ENEMY"
const PLAYER_N: StringName = &"RESULT_PLAYER_N"
const UNITS_BUILT: StringName = &"RESULT_UNITS_BUILT"
const UNITS_LOST: StringName = &"RESULT_UNITS_LOST"
const BUILDINGS_LOST: StringName = &"RESULT_BUILDINGS_LOST"
const CREDITS_HARVESTED: StringName = &"RESULT_CREDITS_HARVESTED"
const XP_GAINED: StringName = &"RESULT_XP_GAINED"
const XP_TOTAL: StringName = &"RESULT_XP_TOTAL"
## Translator note: the first %d is the XP earned in this rank, the second the XP it takes.
const XP_PROGRESS: StringName = &"RESULT_XP_PROGRESS"
## Translator note: %d the XP still missing to the next rank, then %s what that rank opens, or its
## title when it opens nothing, as in "30 XP to go: Hard opponent".
const XP_TO_GO: StringName = &"RESULT_XP_TO_GO"
## A mission's result (P712).
const NEXT_MISSION: StringName = &"RESULT_NEXT_MISSION"
const RETRY: StringName = &"RESULT_RETRY"
const MISSIONS: StringName = &"RESULT_MISSIONS"
## The stars of a won mission (P670). Translator note: %d the stars this try earned for the
## first time, as in "+1 NEW".
const NEW_STARS: StringName = &"RESULT_NEW_STARS"
## The goal of each star: the win, every bonus goal, and the par.
const STAR_WIN: StringName = &"RESULT_STAR_WIN"
const STAR_BONUS: StringName = &"RESULT_STAR_BONUS"
## Translator note: %s the par time, as in "Par 3:00"; short, so the line never has to run.
const STAR_PAR: StringName = &"RESULT_STAR_PAR"
## Translator note: %s the player's time, as in "you 2:41".
const STAR_YOUR_TIME: StringName = &"RESULT_STAR_YOUR_TIME"
## Translator note: %d the credits of the rewarded retry, as in "+500 retry": that try cannot earn
## the par star (the line's MISSED says so).
const STAR_ASSISTED: StringName = &"RESULT_STAR_ASSISTED"
## Translator note: the stars earned, then the stars a mission has, as in "2/3".
const STAR_COUNT: StringName = &"RESULT_STAR_COUNT"
const RESCUED: StringName = &"RESULT_RESCUED"
const DELIVERED: StringName = &"RESULT_DELIVERED"
## An objective still open when the mission ended (not done, not failed).
const MISSED: StringName = &"RESULT_MISSED"

const ENGLISH: Dictionary[StringName, String] = {
	VICTORY: "VICTORY",
	DEFEAT: "DEFEAT",
	DRAW: "DRAW",
	PLAY_AGAIN: "PLAY AGAIN",
	BACK: "BACK",
	RANK_UP: "RANK UP!",
	MATCH_TIME: "Match time %d:%02d",
	YOU: "You",
	ENEMY: "Enemy",
	PLAYER_N: "P%d",
	UNITS_BUILT: "Units built",
	UNITS_LOST: "Units lost",
	BUILDINGS_LOST: "Buildings lost",
	CREDITS_HARVESTED: "Credits harvested",
	XP_GAINED: "+%d XP",
	XP_TOTAL: "%d XP",
	XP_PROGRESS: "%d / %d XP",
	XP_TO_GO: "%d XP to go: %s",
	NEXT_MISSION: "NEXT MISSION",
	RETRY: "RETRY",
	MISSIONS: "MISSIONS",
	NEW_STARS: "+%d NEW",
	STAR_WIN: "Win",
	STAR_BONUS: "All bonus goals",
	STAR_PAR: "Par %s",
	STAR_YOUR_TIME: "you %s",
	STAR_ASSISTED: "+%d retry",
	STAR_COUNT: "%d/%d",
	RESCUED: "Rescued %d",
	DELIVERED: "Delivered %d",
	MISSED: "MISSED",
}

## The stat rows, in the order of the snapshot's counters.
const STAT_KEYS: Array[StringName] = [UNITS_BUILT, UNITS_LOST, BUILDINGS_LOST, CREDITS_HARVESTED]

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


## The title key of a result id ("victory", "defeat" or "draw").
static func title_key(result: String) -> StringName:
	match result:
		"victory":
			return VICTORY
		"defeat":
			return DEFEAT
		"draw":
			return DRAW
	push_error("ResultText: unknown result id '%s'" % result)
	return DRAW
