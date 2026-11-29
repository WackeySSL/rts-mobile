class_name MissionDef
extends Resource
## One single-player mission as the menu sees it (ADR 0056 sections 1 and 13): the stable id, its
## chapter and place, the side, the scenario and its seat, the opponents and their levels (as
## `MatchSetup` takes them), the fixed seed and the par time of the third star. One file per mission
## in `data/missions/<id>.tres`, listed by `MissionCatalog`. The sim part (`MissionRulesDef`) lives
## on the scenario. `id` is a save key forever (`c<chapter>m<place>`). Meta only, never sim.

## The sides a chapter can belong to (the faction ids).
const SIDES: Array[StringName] = [&"fossil", &"renew"]
const MAX_STARS: int = 3

@export var id: StringName = &""
## 1-based: the chapter number and the place in it.
@export var chapter: int = 1
@export var place: int = 1
## The faction id the player plays (`fossil` or `renew`).
@export var side: StringName = &"fossil"
@export_file("*.tres") var scenario_path: String = ""
## 0 keeps the scenario's own `local_player`.
@export var local_seat: int = 0
## Per opponent seat, as `MatchSetup.opponents` and `opponent_levels`.
@export var opponents: Array[AiDef] = []
@export var opponent_levels: Array[AiDifficultyDef] = []
## Every try of a mission uses this seed (a restart keeps it).
@export var match_seed: int = 1
## A win within this many ticks earns the third star; 0 = no third star yet (set by the content
## rows from the bot lengths).
@export var par_ticks: int = 0


## The id a mission at `chapter_number` / `place_number` must have.
static func id_for(chapter_number: int, place_number: int) -> StringName:
	return StringName("c%dm%d" % [chapter_number, place_number])


## A key of the words table (`mission.<id>.<part>`; ADR 0056 section 15), e.g. `title`, `hook`,
## `brief`.
func text_key(part: String) -> String:
	return "mission.%s.%s" % [id, part]


## The stars of a try (ADR 0056 section 13): 0 unless won; 1 for the win, 1 more when every bonus
## objective is done, 1 more for a win within `par_ticks` on a try without the retry bonus.
func stars_for(summary: MatchSummary) -> int:
	if summary == null or summary.outcome != MatchSummary.OUTCOME_WIN:
		return 0
	var stars: int = 1
	if summary.bonus_done:
		stars += 1
	if par_ticks > 0 and summary.ticks <= par_ticks and not summary.assisted:
		stars += 1
	return stars
