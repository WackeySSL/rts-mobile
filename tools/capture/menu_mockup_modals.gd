extends RefCounted
## Developer tool (plan row NS5, no-scroll menus): the two battle modals of the mockups, the pause
## menu and the result screen, drawn with the real theme over a flat stand-in for the battle. The
## frame is the menu screens' own: the safe rect, with the foot banner band as its last row. Stubs:
## no match, no Command. Not part of the game: `tools/capture/` is left out of every export.

const Kit: GDScript = preload("res://tools/capture/menu_mockup_kit.gd")
const FIELD: Color = Color(0.2, 0.27, 0.2)
const GLYPHS: String = "res://assets/art/svg/icons/glyph_%s.svg"
const OBJECTIVE: String = "Destroy every enemy production building and the HQ vehicle."
const CARD_DP: float = 264.0  ## Today 300; the three-button row needs the width.
const ROW_FONT_DP: float = 12.0  ## Theme: 15 sp buttons, 18 sp chips; they do not fit three across.
const MISSION_SCENARIO: String = "res://data/scenarios/mission_c1m3.tres"
const THEME: String = "res://game/ui/theme.tres"


## The frame: field, scrim, the safe margins and a column; `foot` is the band's row.
## Returns [root, content column, foot holder].
static func frame() -> Array:
	var root: Control = Control.new()
	root.theme = load(THEME) as Theme
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var field: ColorRect = ColorRect.new()
	field.color = FIELD
	root.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scrim: PanelContainer = PanelContainer.new()
	scrim.theme_type_variation = &"Scrim"
	root.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin: MarginContainer = MarginContainer.new()
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var full: Rect2 = Rect2(Vector2.ZERO, Vector2(UiScale.current().window_size))
	full = Rect2(Vector2.ZERO, full.size / UiScale.current().stretch_scale)
	var safe: Rect2 = UiScale.safe_rect_base().intersection(full)
	var inset: Vector2i = SafeAreaMargin.inset_px(full, 0.0)
	margin.add_theme_constant_override("margin_left", inset.x)
	margin.add_theme_constant_override("margin_right", inset.x)
	margin.add_theme_constant_override("margin_top", inset.y)
	margin.add_theme_constant_override("margin_bottom", ceili(maxf(full.end.y - safe.end.y, 0.0)))
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	margin.add_child(rows)
	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gap: int = roundi(UiScale.dp(Kit.GAP_DP))
	for side: String in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, gap)
	rows.add_child(pad)
	var column: VBoxContainer = Kit.vbox(pad, Kit.GAP_DP)
	return [root, column, rows]


static func _button(
	parent: Node, text: String, look: StringName, height: float, glyph: String = ""
) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = look
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon = false
	if glyph != "":
		button.icon = load(GLYPHS % glyph) as Texture2D
		button.add_theme_constant_override("icon_max_width", roundi(UiScale.dp(24.0)))
		button.add_theme_constant_override("h_separation", roundi(UiScale.dp(12.0)))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.floor_dp(button, 0.0, height)
	parent.add_child(button)
	return button


## The pause menu as the plan draws it: Resume, [How to play | Settings], [Restart | Surrender |
## Exit] and the chips, 48 dp each. `mission` adds the checklist (the objectives), whose room
## leaves no banner.
static func pause(mission: bool) -> Array:
	var parts: Array = frame()
	var column: VBoxContainer = parts[1]
	var upright: bool = HudLayout.is_portrait()
	var body: BoxContainer = BoxContainer.new()
	body.vertical = upright
	body.add_theme_constant_override("separation", roundi(UiScale.dp(Kit.GAP_DP * 2.0)))
	column.add_child(body)
	var left: VBoxContainer = Kit.vbox(body, Kit.TIGHT_DP)
	if not upright:
		left.custom_minimum_size.x = UiScale.dp(CARD_DP)
	Kit.label(left, "PAUSED", &"CapsBigTitle")
	_card(left, mission)
	var actions: VBoxContainer = Kit.vbox(body, Kit.TIGHT_DP)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(actions, "RESUME", &"PausePrimaryFossil", 56.0, "resume")
	var pair: HBoxContainer = Kit.hbox(actions, Kit.TIGHT_DP)
	_button(pair, "HOW TO PLAY", &"PauseButton", 48.0)
	_button(pair, "SETTINGS", &"PauseButton", 48.0)
	var trio: HBoxContainer = Kit.hbox(actions, Kit.TIGHT_DP)
	_small(_button(trio, "RESTART", &"PauseButton", 48.0))
	_small(_button(trio, "SURRENDER", &"PauseDanger", 48.0))
	_small(_button(trio, "LEAVE" if mission else "EXIT", &"PauseButton", 48.0))
	var chips: HBoxContainer = Kit.hbox(actions, Kit.TIGHT_DP)
	_small(_button(chips, "VIBRATION", &"PauseChipFossil", 48.0))
	_small(_button(chips, "SOUND", &"PauseChipFossil", 48.0))
	_small(_button(chips, "MUSIC", &"PauseChipOff", 48.0))
	return parts


static func _small(button: Button) -> void:
	button.add_theme_font_size_override(&"font_size", roundi(UiScale.dp(ROW_FONT_DP)))
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER


static func _card(parent: Node, mission: bool) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = &"PauseCard"
	parent.add_child(card)
	var rows: VBoxContainer = Kit.vbox(card, Kit.TIGHT_DP)
	var head: HBoxContainer = Kit.hbox(rows, Kit.GAP_DP)
	var badge: PanelContainer = PanelContainer.new()
	badge.theme_type_variation = &"PauseBadgeFossil"
	Kit.floor_dp(badge, 48.0, 48.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(badge)
	var emblem: TextureRect = Kit.glyph(badge, Kit.EMBLEMS[&"fossil"], 32.0)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	Kit.label(words, "MISSION" if mission else "SKIRMISH", &"PauseMuted")
	var catalog: MissionCatalog = load("res://data/missions/catalog.tres") as MissionCatalog
	var name_text: String = "KESTREL FLATS"
	if mission:
		name_text = TranslationServer.translate("mission.c1m3.title").to_upper()
	Kit.label(words, name_text, &"CapsTitle")
	if mission and catalog != null:
		_checklist(rows)
	else:
		var item: HBoxContainer = Kit.hbox(rows, Kit.GAP_DP)
		_circle(item)
		Kit.label(item, OBJECTIVE, &"", true)
	var foot: HBoxContainer = Kit.hbox(rows, Kit.GAP_DP)
	Kit.label(foot, "Time 4:12", &"PauseMuted")
	Kit.label(foot, "Units lost: 3", &"PauseMuted")


static func _circle(parent: Node) -> void:
	var circle: PanelContainer = PanelContainer.new()
	circle.theme_type_variation = &"PauseCheck"
	Kit.floor_dp(circle, 24.0, 24.0)
	circle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(circle)


## A mission's checklist: the objectives not hidden, one line each.
static func _checklist(parent: Node) -> void:
	var scenario: ScenarioDef = load(MISSION_SCENARIO) as ScenarioDef
	for objective: MissionObjectiveDef in scenario.mission.objectives:
		if objective.starts_hidden:
			continue
		var item: HBoxContainer = Kit.hbox(parent, Kit.GAP_DP)
		_circle(item)
		var line: Label = Kit.label(
			item, TranslationServer.translate(objective.text_key), &"", true
		)
		line.clip_text = true
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


## The result of a won mission, the worst case of the plan: a rank-up, the Double XP offer shown and
## NEXT MISSION. One 48 dp button row at the bottom.
static func result() -> Array:
	var parts: Array = frame()
	var column: VBoxContainer = parts[1]
	var upright: bool = HudLayout.is_portrait()
	var plate: PanelContainer = PanelContainer.new()
	plate.theme_type_variation = &"HudPanel"
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(plate)
	var inner: VBoxContainer = Kit.vbox(plate, Kit.GAP_DP)
	var body: BoxContainer = BoxContainer.new()
	body.vertical = upright
	body.add_theme_constant_override("separation", roundi(UiScale.dp(Kit.GAP_DP)))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(body)
	var left: VBoxContainer = Kit.vbox(body, Kit.TIGHT_DP)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head: HBoxContainer = Kit.hbox(left, Kit.GAP_DP)
	Kit.glyph(head, load(GLYPHS % "victory") as Texture2D, 64.0)
	Kit.label(head, "VICTORY", &"CapsBigTitle")
	Kit.label(left, TranslationServer.translate(ResultText.MATCH_TIME) % [6, 12], &"PauseMuted")
	_xp_block(left)
	var ads: AdsSettingsDef = AdsSettingsDef.load_default()
	var offer: Button = _button(
		left, (ads.reward_xp_text % ads.reward_xp_multiplier).to_upper(), &"CapsButton", 48.0
	)
	offer.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right: VBoxContainer = Kit.vbox(body, Kit.TIGHT_DP)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective_lines(right)
	var buttons: HBoxContainer = Kit.hbox(inner, Kit.TIGHT_DP)
	_button(buttons, "MISSIONS", &"CapsButton", 48.0).alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(buttons, "RETRY", &"CapsButton", 48.0).alignment = HORIZONTAL_ALIGNMENT_CENTER
	var next: Button = _button(buttons, "NEXT MISSION ›", &"MenuPrimary", 48.0)
	next.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return parts


static func _xp_block(parent: Node) -> void:
	var def: ProgressionDef = load("res://data/meta/progression.tres") as ProgressionDef
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = &"PauseCard"
	parent.add_child(card)
	var rows: VBoxContainer = Kit.vbox(card, 4.0)
	var line: HBoxContainer = Kit.hbox(rows, Kit.GAP_DP)
	Kit.label(line, TranslationServer.translate(ResultText.RANK_UP), &"MenuEyebrow")
	Kit.label(line, "+210 XP", &"MenuRankLabel")
	var rank_text: String = TranslationServer.translate(ResultText.RANK_LINE)
	Kit.label(rows, rank_text % [4, def.rank_titles[3].to_upper()])
	var bar: ProgressBar = ProgressBar.new()
	bar.theme_type_variation = &"MenuXpBar"
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 60.0
	bar.custom_minimum_size.y = UiScale.dp(12.0)
	rows.add_child(bar)


static func _objective_lines(parent: Node) -> void:
	var scenario: ScenarioDef = load(MISSION_SCENARIO) as ScenarioDef
	var stars: HBoxContainer = Kit.hbox(parent, 4.0)
	for index: int in MissionDef.MAX_STARS:
		var star: TextureRect = Kit.glyph(stars, Kit.STAR_ART, 28.0)
		star.modulate = Color(0.96, 0.71, 0.33) if index < 2 else Color(0.36, 0.45, 0.48)
	Kit.label(stars, "2/3  NEW", &"MenuLockNote")
	var shown: int = 0
	for objective: MissionObjectiveDef in scenario.mission.objectives:
		if shown >= 6:
			break
		shown += 1
		var item: HBoxContainer = Kit.hbox(parent, Kit.GAP_DP)
		Kit.glyph(item, load(GLYPHS % "check") as Texture2D, 20.0)
		var line: Label = Kit.label(
			item, TranslationServer.translate(objective.text_key), &"", true
		)
		line.clip_text = true
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Kit.label(parent, "Rescued 2", &"MenuLockNote")
