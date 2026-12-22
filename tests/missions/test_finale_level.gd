extends GdUnitTestSuite
## The campaign finales' Easy (row 242, the lead and Michael 2026-12-16): row 242 made Skirmish
## Easy gentler (E1-E4), for Skirmish only, so c1m6 and c2m6 play
## `data/missions/ai/easy_finale.tres`, the values Easy had before the row. It differs from the
## shipped Easy in exactly the row's fields (and the Skirmish-only refinery rescue, plan row 238);
## every other field follows the shipped file, so a later Easy row that is meant for the finales
## too has to touch this file on purpose.

const FINALE: String = "res://data/missions/ai/easy_finale.tres"
const EASY: String = "res://data/ai/difficulty/easy.tres"
## The fields rows 242, 253, 268 and 276 changed on Easy, with the values before them, which the
## finales keep (row 253, P1: the first wave at 12:00; P2's floor is row 242's field again;
## row 268: the wave cap and the two shares; row 276: the income).
const BEFORE_ROW_242: Dictionary[String, int] = {
	"wave_first_tick": 6300,
	"adapt_floor": 2000,
	"wave_jitter_ticks": 450,
	"retreat_percent": 0,
	"retreat_ratio_percent": 0,
	"all_in_tick": 12600,
	"wave_max_value": 5000,
	"adapt_army_percent": 70,
	"adapt_defence_percent": 50,
	"income_percent": 100,
}
## Skirmish-only fields that are not the finales' business (the refinery rescue, plan row 238).
const SKIRMISH_ONLY: Array[String] = ["refinery_rescue", "tanker_reserve"]


func test_both_finales_play_the_finale_level() -> void:
	for id: String in ["c1m6", "c2m6"]:
		var mission: MissionDef = load("res://data/missions/%s.tres" % id) as MissionDef
		assert_int(mission.opponent_levels.size()).override_failure_message(id).is_equal(1)
		var level: AiDifficultyDef = mission.opponent_levels[0]
		assert_str(level.resource_path).override_failure_message(id).is_equal(FINALE)


func test_the_finale_level_is_easy_before_row_242() -> void:
	var finale: AiDifficultyDef = load(FINALE) as AiDifficultyDef
	var easy: AiDifficultyDef = load(EASY) as AiDifficultyDef
	assert_str(String(finale.id)).is_equal("easy")
	var checked: int = 0
	for property: Dictionary in finale.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var name: String = property["name"]
		if name in SKIRMISH_ONLY:
			continue
		checked += 1
		if BEFORE_ROW_242.has(name):
			assert_int(finale.get(name)).override_failure_message(name).is_equal(
				BEFORE_ROW_242[name]
			)
			assert_bool(easy.get(name) != finale.get(name)).override_failure_message(name).is_true()
		else:
			(
				assert_bool(finale.get(name) == easy.get(name))
				. override_failure_message("%s differs from the shipped Easy" % name)
				. is_true()
			)
	assert_int(checked).is_greater(50)
	# The rescue (plan row 238) is Skirmish Easy's; a mission never has a rescue seat, and the
	# finale level leaves it at its default.
	assert_array([finale.refinery_rescue, easy.refinery_rescue]).is_equal([0, 1])
