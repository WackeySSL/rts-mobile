class_name RankText
extends RefCounted
## The English table of the Rank screen's trophy and progress parts (ADR 0054 section 8; same
## pattern as `MainMenuText`). The trophy names and hints are data (`data/meta/trophies.tres`) and
## go through `tr()` where they are shown. Headings and column heads are upper case because the
## theme's eyebrow has no case property.

# Tabs (NS16).
const TAB_RANK: StringName = &"RANK_TAB_RANK"
const TAB_TROPHIES: StringName = &"RANK_TAB_TROPHIES"
const TAB_RECORD: StringName = &"RANK_TAB_RECORD"
# Trophies (P673d).
const TROPHIES: StringName = &"RANK_TROPHIES"
const TROPHIES_COUNT: StringName = &"RANK_TROPHIES_COUNT"
const EARNED: StringName = &"RANK_EARNED"
const PROGRESS: StringName = &"RANK_PROGRESS"
# Progress (P673e).
const WINS_GRID: StringName = &"RANK_WINS_GRID"
const CELL_LOCKED: StringName = &"RANK_CELL_LOCKED"
const LESSONS: StringName = &"RANK_LESSONS"
const MATCHES: StringName = &"RANK_MATCHES"
const WINS: StringName = &"RANK_WINS"
const TIME_PLAYED: StringName = &"RANK_TIME_PLAYED"
const FASTEST_WIN: StringName = &"RANK_FASTEST_WIN"
const OF: StringName = &"RANK_OF"
const TIME_SHORT: StringName = &"RANK_TIME_SHORT"
const TIME_LONG: StringName = &"RANK_TIME_LONG"
const FASTEST: StringName = &"RANK_FASTEST"
const NO_WIN: StringName = &"RANK_NO_WIN"

# What a rank opens (row 273, `RankUnlock`).
## Translator note: %s the level's name, as in "Hard opponent".
const OPPONENT: StringName = &"RANK_OPPONENT"
## Translator note: %s the map's name, as in "New map open: River Valley".
const NEW_MAP: StringName = &"RANK_NEW_MAP"
## Translator note: %s the level's name, as in "New opponent open: Hard".
const NEW_OPPONENT: StringName = &"RANK_NEW_OPPONENT"
## Translator note: %d the XP still missing, then %s the next rank's title ("140 XP to Lancer").
const TO_NEXT: StringName = &"RANK_TO_NEXT"
# How you earn XP (row 273, `EarnXpBox`).
const EARN: StringName = &"RANK_EARN"
const EARN_WIN: StringName = &"RANK_EARN_WIN"
const EARN_DRAW: StringName = &"RANK_EARN_DRAW"
const EARN_DEFEAT: StringName = &"RANK_EARN_DEFEAT"
const EARN_MINUTE: StringName = &"RANK_EARN_MINUTE"
const EARN_MISSION: StringName = &"RANK_EARN_MISSION"
const EARN_STAR: StringName = &"RANK_EARN_STAR"
const EARN_LESSON: StringName = &"RANK_EARN_LESSON"
const EARN_PLAIN: StringName = &"RANK_EARN_PLAIN"
const EARN_PLUS: StringName = &"RANK_EARN_PLUS"
## Translator note: %d the minutes that count, then the percent on Easy and on Hard.
const EARN_NOTE: StringName = &"RANK_EARN_NOTE"

const ENGLISH: Dictionary[StringName, String] = {
	TAB_RANK: "RANK",
	TAB_TROPHIES: "TROPHIES",
	TAB_RECORD: "RECORD",
	TROPHIES: "TROPHIES",
	TROPHIES_COUNT: "TROPHIES  %d / %d",
	EARNED: "EARNED",
	PROGRESS: "%d/%d",
	WINS_GRID: "WINS BY MAP AND LEVEL",
	CELL_LOCKED: "RANK %d",
	LESSONS: "Lessons done",
	MATCHES: "Matches played",
	WINS: "Wins",
	TIME_PLAYED: "Time played",
	FASTEST_WIN: "Fastest win",
	OF: "%d / %d",
	TIME_SHORT: "%d min %02d s",
	TIME_LONG: "%d h %02d min",
	FASTEST: "%d:%02d",
	NO_WIN: "None yet",
	OPPONENT: "%s opponent",
	NEW_MAP: "New map open: %s",
	NEW_OPPONENT: "New opponent open: %s",
	TO_NEXT: "%d XP to %s",
	EARN: "HOW YOU EARN XP",
	EARN_WIN: "Win",
	EARN_DRAW: "Draw",
	EARN_DEFEAT: "Defeat",
	EARN_MINUTE: "Each minute",
	EARN_MISSION: "Mission won",
	EARN_STAR: "Each new star",
	EARN_LESSON: "Lesson",
	EARN_PLAIN: "%d",
	EARN_PLUS: "+%d",
	EARN_NOTE: "Time counts for %d minutes. Easy pays %d %% for the result, Hard %d %%.",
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
