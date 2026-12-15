class_name VideoCard
extends Resource
## A card of the store and social videos (plan row V3, ADR 0058 section 6), drawn by `CardLayer`
## from `from_tick` up to `to_tick`:
## - `wordmark`: the AppCode ApS wordmark alone on the dark card (the video's first second);
## - `title`: TREADLINE over gameplay;
## - `tagline`: the tagline over gameplay;
## - `end`: the end card: both emblems and side names, TREADLINE, the tagline and the wordmark;
## - `caption`: a burned-in caption, `text`, over gameplay (most phones play clips muted).
## The words of every kind but `caption` are the game's own (MainMenuText's English table), so the
## video says what the menu says. Tools only: nothing in the game loads it.

const WORDMARK: StringName = &"wordmark"
const TITLE: StringName = &"title"
const TAGLINE: StringName = &"tagline"
const END: StringName = &"end"
const CAPTION: StringName = &"caption"
const KINDS: Array[StringName] = [WORDMARK, TITLE, TAGLINE, END, CAPTION]
## The kinds that cover the whole frame (no gameplay under them): Play's 20 % budget counts them.
const FULL_FRAME: Array[StringName] = [WORDMARK, END]

@export var kind: StringName = CAPTION
@export var from_tick: int = 0
@export var to_tick: int = 15
## The caption's words (only `caption` reads it).
@export var text: String = ""


func shows_at(tick: int) -> bool:
	return tick >= from_tick and tick < to_tick


## What makes the card unusable in a script that ends at `end_tick`; empty when it is fine.
func problems(end_tick: int) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if not KINDS.has(kind):
		found.append("card kind %s is not one of %s" % [kind, KINDS])
	if from_tick < 0 or from_tick >= to_tick or to_tick > end_tick + 1:
		found.append("the %s card has no ticks inside the script" % kind)
	if kind == CAPTION and text.strip_edges().is_empty():
		found.append("the caption at tick %d has no text" % from_tick)
	return found
