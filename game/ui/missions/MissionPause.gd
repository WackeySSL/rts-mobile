class_name MissionPause
extends RefCounted
## The pause menu in a mission (ADR 0056 sections 13 and 14, plan row P710b): the card's objective
## checklist and the words of its Leave. Every objective that is not HIDDEN is one line (one text
## line, a `TickerLabel` that runs when it does not fit: NS20), its state
## as a glyph and a word (DONE, FAILED, BONUS; never colour alone), its words and its progress in
## words, the same line the objective card shows (`MissionCardWords.line`). The lines are made the
## first time the menu opens on a mission and only written after; the pause menu fills them on
## open (the match is paused, so nothing changes while it stands). Leave asks first ("Leave the
## mission? It starts over next time.") and ends the try with no award and no resume file
## (`MenuFlow.return_to_menu`, `ResumeStore`), landing on the Missions screen.

const KICKER: StringName = &"mission.pause.kicker"
const LEAVE: StringName = &"mission.pause.leave"
const LEAVE_QUESTION: StringName = &"mission.pause.leave_question"
const LEAVE_DETAIL: StringName = &"mission.pause.leave_detail"
const LEAVE_YES: StringName = &"mission.pause.leave_yes"
const GLYPHS: String = "res://assets/art/svg/icons/%s.svg"
const GLYPH_DP: float = 24.0  ## As the skirmish's checklist circle (PauseMenu.CHECK_DP).
const GAP_DP: float = 12.0  ## The glyph's gap to the words (PauseMenu's GAP_DP).

## The checklist's column in the pause card.
var list: VBoxContainer
var _glyphs: Array[TextureRect] = []
var _texts: Array[TickerLabel] = []


func _init(column: VBoxContainer) -> void:
	list = column
	list.name = &"Checklist"
	list.visible = false


## The mission's id when `setup` is a mission's, else empty.
static func mission_of(setup: MatchSetup) -> StringName:
	return setup.mission_id if setup != null else &""


## The words of mission `mission_id`'s title, upper case ("" when the catalog does not know it).
static func title(mission_id: StringName) -> String:
	var def: MissionDef = MissionCatalog.load_default().find(mission_id)
	return TranslationServer.translate(def.text_key("title")).to_upper() if def != null else ""


## Writes the checklist from `snap` and the mission's objectives (`defs`) as `player` may know it
## (the fog holds, as on the card); `words` translates a key.
func fill(
	snap: MatchSnapshot, defs: Array[MissionObjectiveDef], words: Callable, player: int
) -> void:
	var count: int = snap.mission_obj_state.size() if snap != null else 0
	while _texts.size() < count:
		_add_line()
	for objective: int in _texts.size():
		var line: Control = _texts[objective].get_parent() as Control
		line.visible = (
			objective < count
			and snap.mission_obj_state[objective] != MissionObjectiveDef.State.HIDDEN
		)
		if not line.visible:
			continue
		line.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
		var text: String = ""
		if objective < defs.size():
			text = words.call(defs[objective].text_key)
		_texts[objective].text = MissionCardWords.line(snap, objective, text, words, player)
		_glyphs[objective].texture = load(GLYPHS % MissionCardWords.glyph(snap, objective))


## Reads the player's Reduced effects again on every line (the Settings overlay may have switched
## it while the menu stood).
func follow_prefs() -> void:
	for text: TickerLabel in _texts:
		text.follow_prefs()


## Line `index`'s text and glyph, for the tests ("" and null for a hidden line).
func line_text(index: int) -> String:
	var shown: bool = index < _texts.size() and (_texts[index].get_parent() as Control).visible
	return _texts[index].text if shown else ""


func line_glyph(index: int) -> Texture2D:
	var shown: bool = index < _glyphs.size() and (_glyphs[index].get_parent() as Control).visible
	return _glyphs[index].texture if shown else null


func _add_line() -> void:
	var line: HBoxContainer = HBoxContainer.new()
	var glyph: TextureRect = TextureRect.new()
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(GLYPH_DP, GLYPH_DP)
	glyph.add_child(floor_dp)
	# One line that runs when it does not fit (NS20, ADR 0066; Michael, 2026-12-08: the whole
	# line, its numbers too); five wrapped lines do not fit the floor in either orientation.
	var text: TickerLabel = TickerLabel.new()
	text.label_variation = &"Label"
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(glyph)
	line.add_child(text)
	list.add_child(line)
	_glyphs.append(glyph)
	_texts.append(text)
