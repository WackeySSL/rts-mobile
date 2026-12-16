class_name MissionResult
extends VBoxContainer
## The result screen's body for a mission (ADR 0056 section 14, plan row P712), in place of the
## skirmish's units table: the objectives as the match ended, each with its glyph and its state
## word (DONE, FAILED, BONUS; never colour alone) and the card's own line (`MissionCardWords`). An
## objective still open at the end reads as the match left it: a FAIL objective that never failed
## (keep a group alive) was held, so DONE with the check; any other reads MISSED with its progress.
## After a win the stars (P670, Michael's look of 2026-12-14): one line per star, each with a star
## glyph (lit or dim) and its state word, so a star never rests on colour: "DONE · Win" (ended by
## the count, "2/3", and "+1 NEW" when this try earned stars for the first time), the bonus
## goals ("All bonus goals") and the par ("MISSED · Par 3:00 · you 4:50", short so the player's
## time shows without the line running; on a retry with the rewarded credits "MISSED · Par 3:00 ·
## +500 retry"; no par line when the mission has no par). Under them the rescued and delivered
## counts when they are above 0. The objectives come from the end snapshot (`show_objectives`),
## the stars and counts from the score (`show_score`), which may land a moment later. Words:
## `ResultText`. An objective's line is a Label (`GOAL_VARIATION`) right of its glyph that wraps
## onto a second line when it is longer than the column, never cut at either end (Michael,
## 2026-12-16, NS22's look pass). A star's line is one `TickerLabel` that runs when it is longer
## than the column (plan row NS21, ADR 0066, Michael's running line of 2026-12-08); it clips to its
## own rect, so a running line never passes under the glyph.

## The stars' lines, in `stars_for`'s order: the win, the bonus goals, the par.
enum Star { WIN, BONUS, PAR }

const GLYPHS: String = "res://assets/art/svg/icons/%s.svg"
const STAR_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_star.svg")
const TOKENS: StringName = &"HudTokens"
const GLYPH_DP: float = 24.0
const STAR_DP: float = 32.0
const GAP_DP: float = 12.0
## An objective's line: the drawer's narrow caption face (Roboto Condensed Bold 14) in the body
## text's colour, so the worst mission's wrapped lines still fit the floor (NS22's look pass,
## Michael 2026-12-16; the body face wrapped too often).
const GOAL_VARIATION: StringName = &"ResultGoalLine"

var _lines: VBoxContainer
var _stars_box: VBoxContainer
var _star_glyphs: Array[TextureRect] = []
var _star_lines: Array[TickerLabel] = []
var _count: Label
var _new: Label
var _rescued: Label
var _delivered: Label


func _init() -> void:
	name = &"MissionResult"
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines = VBoxContainer.new()
	_lines.name = &"Objectives"
	add_child(_lines)
	_stars_box = VBoxContainer.new()
	_stars_box.name = &"Stars"
	_stars_box.visible = false
	add_child(_stars_box)
	for star: int in MissionDef.MAX_STARS:
		var line: TickerLabel = _row(_stars_box, STAR_ART)
		line.get_parent().name = StringName("Star%d" % star)
		_star_glyphs.append(line.get_parent().get_child(0) as TextureRect)
		_star_lines.append(line)
	# The count and NEW end the win's line (short on every mission): no head row of their own,
	# so the worst case still fits the floor upright.
	var first: Node = _star_lines[Star.WIN].get_parent()
	_count = _label(first, "", &"Label")  # The line's own height: the floor has no px to spare.
	_count.name = &"StarCount"
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_new = _label(first, "", &"MenuEyebrow")
	_new.name = &"NewStars"
	_new.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rescued = _label(self, "", &"Label")
	_rescued.name = &"Rescued"
	_delivered = _label(self, "", &"Label")
	_delivered.name = &"Delivered"


## The objectives of `snap` (its end) with the words of `defs`, as `player` knows them; a hidden one
## has no line. Made again for each ended match.
func show_objectives(
	snap: MatchSnapshot, defs: Array[MissionObjectiveDef], player: int, words: Callable
) -> void:
	MissionText.register()  # The objectives' and the card's words.
	for line: Node in _lines.get_children():
		_lines.remove_child(line)
		line.free()
	for objective: int in snap.mission_obj_state.size():
		if snap.mission_obj_state[objective] == MissionObjectiveDef.State.HIDDEN:
			continue
		var text: String = words.call(defs[objective].text_key) if objective < defs.size() else ""
		var line: PackedStringArray = _line(snap, objective, text, words, player)
		_goal_row(_lines, load(GLYPHS % line[0]) as Texture2D).text = line[1]
	_stars_box.visible = false
	_rescued.visible = false
	_delivered.visible = false
	apply_dp()


## The lines' glyph gap in dp, again on each fill and on each turn of the phone (ResultScreen).
func apply_dp() -> void:
	var gap: int = roundi(UiScale.dp(GAP_DP))
	for row: Node in _lines.get_children() + _stars_box.get_children():
		(row as Control).add_theme_constant_override("separation", gap)


## One line: a glyph, then a `TickerLabel` that takes the rest of the row (its clip keeps a running
## line right of the glyph).
func _row(parent: Node, art: Texture2D) -> TickerLabel:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	_glyph(row, art, GLYPH_DP)
	var label: TickerLabel = TickerLabel.new()
	label.label_variation = &"Label"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	return label


## One objective's line: a glyph, then a Label that takes the rest of the row and wraps there.
func _goal_row(parent: Node, art: Texture2D) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	_glyph(row, art, GLYPH_DP)
	var label: Label = _label(row, "", GOAL_VARIATION)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


## Objective `objective`'s glyph name and line at the end of the match (see the header).
func _line(
	snap: MatchSnapshot, objective: int, text: String, words: Callable, player: int
) -> PackedStringArray:
	if snap.mission_obj_state[objective] != MissionObjectiveDef.State.ACTIVE:
		return PackedStringArray(
			[
				MissionCardWords.glyph(snap, objective),
				MissionCardWords.line(snap, objective, text, words, player),
			]
		)
	var role: int = snap.mission_objectives[
		objective * MissionLoad.Obj.STRIDE + MissionLoad.Obj.ROLE
	]
	var separator: String = words.call(MissionCardWords.SEPARATOR)
	if role == MissionObjectiveDef.Role.FAIL:  # Held to the end.
		var done: StringName = MissionCardWords.STATE[MissionObjectiveDef.State.DONE]
		return PackedStringArray(
			["glyph_check", separator.join(PackedStringArray([words.call(done), text]))]
		)
	var parts: PackedStringArray = PackedStringArray()
	if role == MissionObjectiveDef.Role.BONUS:
		parts.append(words.call(MissionCardWords.BONUS))
	parts.append(words.call(ResultText.MISSED))
	parts.append(text)
	var progress: String = MissionCardWords.progress_words(snap, objective, words, player)
	if progress != "":
		parts.append(progress)
	return PackedStringArray([MissionCardWords.glyph(snap, objective), separator.join(parts)])


## The stars of `award` (a win's; none for a loss, a null award), each line read from `summary`
## and `def` as `MissionDef.stars_for` counts them, and the counts of `summary`.
func show_score(summary: MatchSummary, award: XpAward, def: MissionDef = null) -> void:
	MissionText.register()  # The state words.
	_stars_box.visible = award != null
	if award != null:
		var lines: PackedStringArray = star_words(summary, def, tr)
		var earned: Array[bool] = star_earned(summary, def)
		for star: int in _star_lines.size():
			_star_lines[star].get_parent().visible = lines[star] != ""
			_star_lines[star].text = lines[star]
			var lit: bool = earned[star]
			_star_glyphs[star].modulate = get_theme_color(&"money" if lit else &"text_mute", TOKENS)
		_count.text = tr(ResultText.STAR_COUNT) % [award.stars, MissionDef.MAX_STARS]
		_new.visible = award.new_stars > 0
		_new.text = tr(ResultText.NEW_STARS) % award.new_stars
		apply_dp()
	var rescued: int = summary.captives_rescued if summary != null else 0
	var delivered: int = summary.items_delivered if summary != null else 0
	_rescued.visible = rescued > 0
	_rescued.text = tr(ResultText.RESCUED) % rescued
	_delivered.visible = delivered > 0
	_delivered.text = tr(ResultText.DELIVERED) % delivered


## Which stars a win earned, in `Star` order, as `MissionDef.stars_for` counts them.
static func star_earned(summary: MatchSummary, def: MissionDef) -> Array[bool]:
	var par: int = def.par_ticks if def != null else 0
	var bonus: bool = summary != null and summary.bonus_done
	var timed: bool = summary != null and par > 0 and summary.ticks <= par and not summary.assisted
	return [true, bonus, timed]


## Each star's line after a win, in `Star` order (`words` turns a key into text): its state word,
## then its goal; "" for the par line of a mission with no par. The times are whole seconds, the
## player's rounded up, so a miss never reads as the par.
static func star_words(
	summary: MatchSummary, def: MissionDef, words: Callable
) -> PackedStringArray:
	var earned: Array[bool] = star_earned(summary, def)
	var separator: String = words.call(MissionCardWords.SEPARATOR)
	var states: PackedStringArray = PackedStringArray()
	for got: bool in earned:
		var key: StringName = MissionCardWords.STATE[MissionObjectiveDef.State.DONE]
		states.append(words.call(key if got else ResultText.MISSED))
	var out: PackedStringArray = PackedStringArray(
		[
			separator.join(PackedStringArray([states[Star.WIN], words.call(ResultText.STAR_WIN)])),
			separator.join(
				PackedStringArray([states[Star.BONUS], words.call(ResultText.STAR_BONUS)])
			),
			"",
		]
	)
	var par: int = def.par_ticks if def != null else 0
	if par <= 0:
		return out
	var parts: PackedStringArray = PackedStringArray(
		[states[Star.PAR], words.call(ResultText.STAR_PAR) % clock(par, false)]
	)
	if summary != null and summary.assisted:
		parts.append(words.call(ResultText.STAR_ASSISTED) % _retry_credits())
	else:
		var ticks: int = summary.ticks if summary != null else 0
		parts.append(words.call(ResultText.STAR_YOUR_TIME) % clock(ticks, true))
	out[Star.PAR] = separator.join(parts)
	return out


## `ticks` as "m:ss", whole seconds; `round_up` for the player's time (a part second counts).
@warning_ignore("integer_division")
static func clock(ticks: int, round_up: bool) -> String:
	var seconds: int = (ticks + (Sim.TICK_RATE - 1 if round_up else 0)) / Sim.TICK_RATE
	return "%d:%02d" % [seconds / 60, seconds % 60]


## The credits of the rewarded retry, from the ads data (`MissionRetryOffer`'s amount).
static func _retry_credits() -> int:
	var settings: AdsSettingsDef = AdsSettingsDef.load_default()
	return settings.reward_retry_credits if settings != null else 0


## Whether star `star` (`Star`) is lit, for the tests.
func star_lit(star: int) -> bool:
	return _stars_box.visible and _star_glyphs[star].modulate == get_theme_color(&"money", TOKENS)


## Star `star`'s line as shown ("" while hidden), for the tests.
func star_line(star: int) -> String:
	var shown: bool = _stars_box.visible and _star_lines[star].is_visible_in_tree()
	return _star_lines[star].text if shown else ""


func star_count_text() -> String:
	return _count.text if _stars_box.visible else ""


## The NEW tag ("+1 NEW"), "" while no star is new.
func new_stars_text() -> String:
	return _new.text if _stars_box.visible and _new.visible else ""


func objective_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for row: Node in _lines.get_children():
		out.append((row.get_child(1) as Label).text)
	return out


func _glyph(parent: Node, art: Texture2D, dp: float) -> TextureRect:
	var glyph: TextureRect = TextureRect.new()
	glyph.texture = art
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = Vector2(dp, dp)
	glyph.add_child(floor_dp)
	parent.add_child(glyph)
	return glyph


func _label(parent: Node, key: StringName, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = tr(key) if key != &"" else ""
	parent.add_child(label)
	return label
