class_name MissionResult
extends VBoxContainer
## The result screen's body for a mission (ADR 0056 section 14, plan row P712), in place of the
## skirmish's units table: the objectives as the match ended, each with its glyph and its state
## word (DONE, FAILED, BONUS; never colour alone) and the card's own line (`MissionCardWords`). An
## objective still open at the end reads as the match left it: a FAIL objective that never failed
## (keep a group alive) was held, so DONE with the check; any other reads MISSED with its progress;
## the
## three stars after a win, the earned ones lit and each one earned for the first time marked NEW,
## with "2/3" beside them, so the count never rests on colour; and the rescued and delivered counts
## when they are above 0. The objectives come from the end snapshot (`show_objectives`), the stars
## and counts from the score (`show_score`), which may land a moment later. Words: `ResultText`.
## Each objective is one line, a `TickerLabel` that runs when it is longer than the column (plan row
## NS21, ADR 0066, Michael's running line of 2026-12-08): five wrapped lines do not fit the floor.

const GLYPHS: String = "res://assets/art/svg/icons/%s.svg"
const STAR_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_star.svg")
const TOKENS: StringName = &"HudTokens"
const GLYPH_DP: float = 24.0
const STAR_DP: float = 32.0
const GAP_DP: float = 12.0

var _lines: VBoxContainer
var _stars_row: HBoxContainer
var _stars: Array[TextureRect] = []
var _new_tags: Array[Label] = []
var _count: Label
var _rescued: Label
var _delivered: Label


func _init() -> void:
	name = &"MissionResult"
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines = VBoxContainer.new()
	_lines.name = &"Objectives"
	add_child(_lines)
	_stars_row = HBoxContainer.new()
	_stars_row.name = &"Stars"
	_stars_row.visible = false
	add_child(_stars_row)
	for index: int in MissionDef.MAX_STARS:
		var slot: VBoxContainer = VBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		_stars_row.add_child(slot)
		var star: TextureRect = _glyph(slot, STAR_ART, STAR_DP)
		star.name = StringName("Star%d" % index)
		_stars.append(star)
		var tag: Label = _label(slot, ResultText.NEW, &"CapsTitle")
		tag.name = StringName("New%d" % index)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_new_tags.append(tag)
	_count = _label(_stars_row, "", &"NumberLabel")
	_count.name = &"StarCount"
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
		var row: HBoxContainer = HBoxContainer.new()
		_lines.add_child(row)
		var text: String = words.call(defs[objective].text_key) if objective < defs.size() else ""
		var line: PackedStringArray = _line(snap, objective, text, words, player)
		_glyph(row, load(GLYPHS % line[0]) as Texture2D, GLYPH_DP)
		var label: TickerLabel = TickerLabel.new()
		label.label_variation = &"Label"
		label.text = line[1]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
	_stars_row.visible = false
	_rescued.visible = false
	_delivered.visible = false
	apply_dp()


## The lines' glyph gap in dp, again on each fill and on each turn of the phone (ResultScreen).
func apply_dp() -> void:
	for row: Node in _lines.get_children():
		(row as Control).add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))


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


## The stars of `award` (a win's; none for a loss, a null award) and the counts of `summary`.
func show_score(summary: MatchSummary, award: XpAward) -> void:
	_stars_row.visible = award != null
	if award != null:
		var first_new: int = award.stars - award.new_stars
		for index: int in _stars.size():
			var earned: bool = index < award.stars
			_stars[index].modulate = get_theme_color(&"money" if earned else &"text_mute", TOKENS)
			_new_tags[index].modulate.a = float(earned and index >= first_new)  # Keeps its room.
		_count.text = tr(ResultText.STAR_COUNT) % [award.stars, MissionDef.MAX_STARS]
	var rescued: int = summary.captives_rescued if summary != null else 0
	var delivered: int = summary.items_delivered if summary != null else 0
	_rescued.visible = rescued > 0
	_rescued.text = tr(ResultText.RESCUED) % rescued
	_delivered.visible = delivered > 0
	_delivered.text = tr(ResultText.DELIVERED) % delivered


## Whether star `index` is lit and marked NEW, for the tests.
func star_lit(index: int) -> bool:
	return _stars_row.visible and _stars[index].modulate == get_theme_color(&"money", TOKENS)


func star_new(index: int) -> bool:
	return _stars_row.visible and _new_tags[index].modulate.a > 0.0


func star_count_text() -> String:
	return _count.text if _stars_row.visible else ""


func objective_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for row: Node in _lines.get_children():
		out.append((row.get_child(1) as TickerLabel).text)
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
