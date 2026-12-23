class_name ResultScreen
extends ModalFrame
## The result screen (ADR 0019 section 6, plan P90): on `match_ended` it covers the HUD with the
## outcome as an emblem and a word, the match time and each player's units built and lost, buildings
## lost and credits harvested, from the published snapshot. Started from the menu (`MenuFlow` owns
## the match, ADR 0043 section 6) the buttons are the flow's: "Back" awaits `leave_match()` (counts
## the match, then the menu; the Tutorial screen after a lesson) and "Play again" awaits
## `restart()`; a second tap while one runs does nothing. Started from the dev menu, "Play again"
## opens a new main scene for the same scenario, opponents and level, and "Back" the dev menu. The
## screen also shows the XP the match paid and the rank bar filling from the old XP to the new (a
## rank-up restarts the bar in the new rank, ADR 0045) between the badges of this rank and the next
## with what a rank opens under them (`ResultRank`, row 273), and plays the victory or defeat sting
## once. Sideways the match time heads the table's side, upright it stands under the title; on a
## mission's card under the outcome's word.
## Sideways the banner and the table stand side by side, upright one above the other; it fits one
## screen at the floor (plan row NS21, ADR 0066, the NS5 mockup): the buttons are one row of 48 dp,
## NEXT MISSION in it too, and "RANK UP" leads the gain's line.
## The `OfferSlot` under the XP in the banner's pane (game/ui/menu/OfferSlot.gd) is hidden and 0
## tall while it holds no visible child; its one child is the `DoubleXpOffer` (game/ui/ads/, plan
## P432), which owns every ad call and shows only for a scored award. This script calls no ad; it
## hands the offer the award and follows `Progression.xp_changed`, so a Double XP bonus moves the
## bar.
## A mission (P712, ADR 0056 section 14; MenuFlow's setup names it) shows `MissionResult` in place
## of the units table: the objectives as the match ended, the stars once scored (NEW on each first
## earned) and the rescued and delivered counts. Its buttons are NEXT MISSION (first in the row,
## only while `MenuFlow.next_mission()` names one; `start_mission`), RETRY (`restart`, the mission's
## own seed) and MISSIONS (`leave_match` to the Missions screen). The banner rule is the skirmish's.
## A lost mission (P733) puts the `MissionRetryOffer` in the slot in place of the Double XP offer (a
## loss pays no XP, and the screen keeps one offer): "RETRY WITH +500 CREDITS", only while the ad is
## ready. Its grant runs in the reward callback (the ads layer saves it); the screen then starts the
## mission through `MenuFlow.start_mission`, which takes the grant, as RETRY's buttons wait.

## The phone's Back button was used on the shown result (UiSounds plays the back cue).
signal back_requested

const MenuFlowScript: GDScript = preload("res://game/ui/menu/menu_flow_service.gd")
const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const AudioServiceScript: GDScript = preload("res://game/view/audio/audio_service.gd")
const XP_FILL_SECONDS: float = 1.2  ## The whole fill; a rank-up gives each half its share.
const EMBLEM_ART: String = "res://assets/art/svg/icons/glyph_%s.svg"
const EMBLEM_DP: float = 64.0
## Sideways a mission's objectives get a column of their own width (at most half the safe width),
## so their lines never take the width of the star row or wrap into a tall, narrow panel.
const MISSION_COLUMN_DP: float = 460.0
const TIME_GAP_DP: float = 8.0  ## Sideways, between the match time and the table under it.
## The buttons' floor (plan row NS21, ADR 0066): 48 dp each way, the touch floor, so the worst
## case (a mission won with a rank-up, the offer and NEXT MISSION) fits the floor with its three
## buttons in one row; each is as wide as its word, and the row shares what is left.
const ROW_BUTTON_DP: Vector2 = Vector2(48.0, 48.0)
const BUTTON_LOOK: StringName = &"ResultRow"  ## RETRY (PLAY AGAIN) and MISSIONS (BACK).
## The offer's button: 12 sp, one line (no wrap), so sideways its pane is as wide as the offer.
const OFFER_LOOK: StringName = &"PauseRow"
## NEXT MISSION's fill per side id (`PauseMenu.SIDES`' keys): Resume's accent at the row's size.
const PRIMARY_LOOKS: Dictionary[StringName, StringName] = {
	&"renew": &"ResultPrimary",
	&"fossil": &"ResultPrimaryFossil",
}

@export var runner: MatchRunner
## Tests inject these before the match ends; null means the autoloads. `rank_xp` is the XP each
## rank starts at (from `data/meta/progression.tres` when empty).
var flow: MenuFlowScript = null:
	set = _set_flow
var progression: ProgressionScript = null
var audio: AudioServiceScript = null
var rank_xp: PackedInt32Array = PackedInt32Array()
## The Double XP offer in the slot; tests give it their own ad backend. Freed (null) once a lost
## mission puts the retry offer in its place.
var offer: DoubleXpOffer
## The rewarded retry of a lost mission (P733); in the slot only while the screen shows one.
var retry_offer: MissionRetryOffer
## Makes the retry offer when a lost mission needs it (tests give theirs an ad backend); unset
## means `MissionRetryOffer.new()`.
var retry_factory: Callable = Callable()

var _xp_box: VBoxContainer
var _gained: Label
var _rank_up: Label
var _rank: ResultRank
var _xp_view: Dictionary = {}
var _xp_shown: bool = false
var _fill: Tween
var _sting_played: bool = false
var _leaving: bool = false
var _score_seen: bool = false  ## `match_scored` fired (an award, or none for this match).
var _offer_slot: OfferSlot
var _xp_source: ProgressionScript = null
var _body: BoxContainer
var _words: VBoxContainer  ## The outcome's word beside the emblem.
var _banner: VBoxContainer  ## The outcome, the XP and the offer.
var _side: VBoxContainer  ## The table (or the mission's result), under the time sideways.
var _emblem: TextureRect
var _title: Label
var _time: Label
var _grid: GridContainer
var _again: Button
var _back_button: Button
var _scroll: ScrollContainer  ## The panel's scroll; its bar takes width while it shows.
var _mission: MissionResult
var _next: Button  ## Upright a row of its own over the buttons; sideways first in their row.
var _buttons: HBoxContainer


func _ready() -> void:
	ResultText.register()  # Before any `tr()` below.
	_body = BoxContainer.new()  # Before `super()`, whose `_apply_dp` sizes them.
	_emblem = TextureRect.new()
	_grid = GridContainer.new()
	_rank = ResultRank.new()
	super()
	column.add_child(_body)
	var banner: VBoxContainer = VBoxContainer.new()
	_banner = banner
	_body.add_child(banner)
	var head: HBoxContainer = HBoxContainer.new()
	banner.add_child(head)
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_emblem)
	_words = VBoxContainer.new()
	head.add_child(_words)
	_words.alignment = BoxContainer.ALIGNMENT_CENTER
	_words.add_theme_constant_override("separation", 0)
	_title = add_label(_words, "", &"CapsBigTitle")
	_title.name = &"OutcomeTitle"
	_time = add_label(banner, "", &"NumberLabel")
	_time.name = &"MatchTime"
	_xp_box = VBoxContainer.new()
	_xp_box.name = &"XpBox"
	_xp_box.visible = false
	banner.add_child(_xp_box)
	# "RANK UP" stands at the start of the gained line (the NS5 mockup), not on a line of its own.
	var gained_row: HBoxContainer = HBoxContainer.new()
	_xp_box.add_child(gained_row)
	_rank_up = add_label(gained_row, tr(ResultText.RANK_UP), &"ResultRankUp")
	_rank_up.name = &"RankUp"
	_rank_up.visible = false
	_gained = add_label(gained_row, "", &"CapsTitle")
	_xp_box.add_child(_rank)
	_side = VBoxContainer.new()
	_body.add_child(_side)
	_side.add_child(_grid)
	_mission = MissionResult.new()
	_side.add_child(_mission)
	# The offer stands under the XP in the banner's pane, beside the table sideways and above it
	# upright (the NS5 mockup).
	_offer_slot = OfferSlot.add_to(banner, self)
	offer = DoubleXpOffer.new()
	offer.set_look(OFFER_LOOK, true)
	_offer_slot.add_child(offer)
	_next = _row_button(column, tr(ResultText.NEXT_MISSION), _next_mission)
	_next.name = &"NextMissionButton"
	_next.theme_type_variation = PRIMARY_LOOKS[PauseMenu.FALLBACK_SIDE]
	_next.visible = false
	var row: HBoxContainer = HBoxContainer.new()
	column.add_child(row)
	_buttons = row
	MapSelectText.register()
	_again = _row_button(row, _again_text(), _play_again)
	_again.name = &"PlayAgainButton"
	var floors: Array[Node] = _again.find_children("*", "DpMinSize", false, false)
	if floors.size() == 1:  # Exactly one: a change to `add_button` must not drop the re-pin.
		# After DpMinSize's reset, UiScale and theme.
		(floors[0] as DpMinSize).applied.connect(_pin_again)
	else:
		push_warning("ResultScreen: PLAY AGAIN has %d DpMinSize nodes, not 1" % floors.size())
	_back_button = _row_button(row, tr(ResultText.BACK), _back)
	_back_button.name = &"BackButton"
	_back_button.set_meta(&"ui_cue", &"ui_back")
	var node: Node = panel
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	_scroll = node as ScrollContainer
	if _scroll != null:  # A bar that shows after the pin takes width: re-pin (a no-op when equal).
		_scroll.get_v_scroll_bar().visibility_changed.connect(_pin_again)
	_pin_again()  # After BACK: the pin leaves its width room.
	flow = flow if flow != null else (MenuFlow as MenuFlowScript)  # The setter connects.
	progression = progression if progression != null else (Progression as ProgressionScript)
	audio = audio if audio != null else (AudioService as AudioServiceScript)
	runner.match_ended.connect(_on_match_ended)
	_apply_dp()


## A button of the screen's rows: `add_button`'s, with the `ROW_BUTTON_DP` floor.
func _row_button(parent: Node, text: String, action: Callable) -> Button:
	var button: Button = add_button(parent, text, action)
	button.theme_type_variation = BUTTON_LOOK
	for node: Node in button.find_children("*", "DpMinSize", false, false):
		(node as DpMinSize).min_dp = ROW_BUTTON_DP
	return button


func _apply_dp() -> void:
	super()
	var gap: int = roundi(UiScale.dp(GAP_DP))
	_body.vertical = HudLayout.is_portrait()
	if _gained != null:  # RANK UP and the gain, a gap apart.
		(_gained.get_parent() as Control).add_theme_constant_override("separation", gap)
	if _side != null:
		_rank.tight = _body.vertical and _is_mission()
		for box: VBoxContainer in [_banner, _xp_box]:
			box.add_theme_constant_override("separation", _rank.line_gap_px())
		_side.add_theme_constant_override("separation", roundi(UiScale.dp(TIME_GAP_DP)))
		_place_time()
	# Upright the panes are one column: one gap (P670's star lines need the room at the floor).
	_body.add_theme_constant_override("separation", gap if _body.vertical else gap * 2)
	_grid.add_theme_constant_override("h_separation", gap)
	_emblem.custom_minimum_size = UiScale.dp_vec(EMBLEM_DP, EMBLEM_DP)
	_rank.apply_dp()
	if _mission != null:
		_mission.apply_dp()
	if _mission != null and _next != null:
		var safe: Rect2 = SafeAreaMargin.rect_inside(
			get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
		)
		# The rank's way and the gap keep their width beside it (the floor with a cutout).
		var beside: float = _plate_px() + UiScale.dp(ResultRank.WIDTH_DP) + float(gap * 2)
		var column_px: float = minf(
			UiScale.dp(MISSION_COLUMN_DP), minf(safe.size.x * 0.5, safe.size.x - beside)
		)
		_mission.custom_minimum_size.x = 0.0 if _body.vertical else column_px
		# NEXT MISSION joins RETRY and MISSIONS in their row in both orientations (NS21): its own
		# row upright left the worst case 71 dp over the floor.
		if _next.get_parent() != _buttons:
			_next.reparent(_buttons, false)
			_buttons.move_child(_next, 0)


## The match time: upright under the title's row, sideways on top of the table. A mission's card has
## no room for a line of it at the floor, so there it stands under the outcome's word, smaller.
func _place_time() -> void:
	var home: VBoxContainer = _banner if _body.vertical else _side
	if _is_mission():
		home = _words
	_time.theme_type_variation = &"RankNumber" if _is_mission() else &"NumberLabel"
	if _time.get_parent() != home:
		_time.reparent(home, false)
		home.move_child(_time, 0 if home == _side else 1)


## Whether the card shows a mission's result.
func _is_mission() -> bool:
	return _mission != null and _mission.visible


@warning_ignore("integer_division")
func _on_match_ended(winner: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	var local: int = runner.scenario.local_player
	var result: String = "draw" if winner == 0 else ("victory" if winner == local else "defeat")
	_emblem.texture = load(EMBLEM_ART % result) as Texture2D
	_next.theme_type_variation = PRIMARY_LOOKS[PauseMenu.side_of(snap, local)]
	_emblem.modulate = get_theme_color(StringName(result), &"ResultScreen")
	_title.text = tr(ResultText.title_key(result))
	var seconds: int = snap.match_end_tick / Sim.TICK_RATE
	_time.text = tr(ResultText.MATCH_TIME) % [seconds / 60, seconds % 60]
	for cell: Node in _grid.get_children():
		_grid.remove_child(cell)
		cell.free()
	var counts: Array[PackedInt32Array] = [
		snap.stat_built, snap.stat_lost_units, snap.stat_lost_buildings, _paid_counts(snap)
	]
	var players: int = snap.stat_built.size() - 1
	_grid.columns = players + 1
	add_label(_grid, "", &"Label")
	for player: int in range(1, players + 1):
		var who: String = tr(ResultText.YOU)
		if player != local:
			who = tr(ResultText.ENEMY) if players == 2 else tr(ResultText.PLAYER_N) % player
		add_label(_grid, who, &"Label")
	for line: int in ResultText.STAT_KEYS.size():
		add_label(_grid, tr(ResultText.STAT_KEYS[line]), &"Label")
		for player: int in range(1, players + 1):
			var number: Label = add_label(_grid, str(counts[line][player]), &"NumberLabel")
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var mission: StringName = _mission_id()
	_grid.visible = mission == &""
	_mission.visible = mission != &""
	_next.visible = false
	_back_button.text = tr(ResultText.MISSIONS if mission != &"" else ResultText.BACK)
	var lost: StringName = mission if result != "victory" else &""
	if lost != &"":
		_use_retry_offer()
	if retry_offer != null:
		retry_offer.set_mission(lost)
	_again.text = _again_text()
	if mission != &"":
		var defs: Array[MissionObjectiveDef] = []
		if runner.scenario.mission != null:
			defs = runner.scenario.mission.objectives
		var words: Callable = func(key: StringName) -> String: return tr(String(key))
		_mission.show_objectives(snap, defs, local, words)
	_pin_again()
	_apply_dp()
	_xp_shown = false
	_show_xp()
	_play_sting(result)
	show_over(_again)


## What each side was paid for its harvest, by player: a level may pay its computer less (Easy). The
## step of an unload is the match's rule, which no snapshot carries.
func _paid_counts(snap: MatchSnapshot) -> PackedInt32Array:
	var rules: RulesDef = runner.scenario.rules
	var step: int = rules.credits_per_ore if rules != null else 0
	var out: PackedInt32Array = snap.stat_harvested.duplicate()
	for player: int in mini(out.size(), snap.income_percent.size()):
		out[player] = credits_paid(out[player], snap.income_percent[player], step)
	return out


## The credits that `harvested` cargo paid at `percent`. The sim pays each unload of `step` cargo by
## itself and drops the cents every time (`Harvest.run`: 25 at 25 % is 6, not 6.25), so the whole
## cargo times the percent would be too much; a last, partial load is paid the same way.
@warning_ignore("integer_division")
static func credits_paid(harvested: int, percent: int, step: int) -> int:
	if step <= 0 or percent == WorldLoad.PERCENT:
		return harvested * percent / WorldLoad.PERCENT
	var whole: int = harvested / step * (step * percent / WorldLoad.PERCENT)
	return whole + harvested % step * percent / WorldLoad.PERCENT


## A lost mission: the retry offer takes the slot and the Double XP offer goes (a loss pays no XP),
## so the screen keeps one offer and no offer is ever kept out of the tree.
func _use_retry_offer() -> void:
	if retry_offer != null:
		return
	if offer != null:
		offer.free()  # Leaves the tree first, so its claim on the screen is given up.
		offer = null
	var made: Variant = retry_factory.call() if retry_factory.is_valid() else null
	retry_offer = made as MissionRetryOffer if made != null else MissionRetryOffer.new()
	retry_offer.set_look(OFFER_LOOK, true)
	retry_offer.granted.connect(_on_retry_granted)
	_offer_slot.add_child(retry_offer)


## The retry's reward callback has run (the grant is saved): once the callback is over, start the
## mission; its start takes the grant and waits for the ad to close.
func _on_retry_granted() -> void:
	_retry_mission.call_deferred()


func _retry_mission() -> void:
	var def: MissionDef = flow.current_mission() if _owns() and not _leaving else null
	if def == null:
		return
	_set_leaving(true, false)
	var error: Error = await flow.start_mission(def, true)  # `after_rewarded`: see MenuFlow.
	if error != OK:  # Refused: the grant stays for this mission's next start; the buttons return.
		push_warning("ResultScreen: retry refused (%s)" % error_string(error))
	_set_leaving(false, false)


## Whether `MenuFlow` owns this match (started from the menu), not the dev routes.
func _owns() -> bool:
	return flow != null and flow.current_runner() == runner


func _set_flow(value: MenuFlowScript) -> void:
	if flow != null and flow.match_scored.is_connected(_on_match_scored):
		flow.match_scored.disconnect(_on_match_scored)
	flow = value
	if flow != null:
		flow.match_scored.connect(_on_match_scored)


## The victory or the defeat sting, once per ended match; a draw is not a win.
func _play_sting(result: String) -> void:
	if _sting_played:
		return
	_sting_played = true
	audio.play_music(&"victory" if result == "victory" else &"defeat")


## The award can arrive after the screen showed (a score that lands late): the block shows then.
func _on_match_scored(_summary: MatchSummary, _award: XpAward) -> void:
	_score_seen = true
	if visible:
		_show_xp()


## Shows the XP of the scored match (nothing for a match that paid none) and starts the fill.
func _show_xp() -> void:
	var award: XpAward = flow.last_award() if _owns() else null
	# The offer reserves its space while the screen owns the match and its score is still pending.
	var pending: bool = (
		award == null and _owns() and not _score_seen and flow.last_summary() == null
	)
	if offer != null:
		offer.set_award(award, progression, pending)
	if _mission.visible:  # The stars and counts, and NEXT MISSION once the flow names one.
		var def: MissionDef = flow.current_mission() if _owns() else null
		_mission.show_score(flow.last_summary() if _owns() else null, award, def)
		_next.visible = _owns() and flow.next_mission() != null
		_pin_again()  # Sideways NEXT MISSION shares RETRY's row.
	# The XP box holds its space too (invisible) while the score is pending, so a late award that
	# fills it moves nothing; a score that pays nothing collapses it.
	if not _xp_shown:
		_xp_box.visible = pending
		_xp_box.modulate.a = float(not pending)  # Not a colour: 0 while it only holds space.
	if _xp_shown or award == null:
		return
	if _mission.visible and award.base_xp == 0:  # A replay with no new star: the stars, no box.
		return
	if _xp_source != progression:
		if _xp_source != null:
			_xp_source.xp_changed.disconnect(_on_xp_changed)
		_xp_source = progression
		_xp_source.xp_changed.connect(_on_xp_changed)
	_xp_shown = true
	var table: PackedInt32Array = rank_xp if not rank_xp.is_empty() else _table()
	_xp_view = xp_view(progression.xp(), award.base_xp, table)
	_xp_box.visible = true
	_xp_box.modulate.a = float(_xp_box.visible)  # 1: shown.
	_gained.text = tr(ResultText.XP_GAINED) % award.base_xp
	_rank_up.visible = false
	var line_xp: int = _xp_view["old"] if _xp_view["rank_up"] else _xp_view["total"]
	_show_rank(_xp_view["old_rank"], _xp_view["from_floor"], _xp_view["from_next"], line_xp)
	_rank.bar.value = _xp_view["old"]
	if _fill != null:
		_fill.kill()
	_fill = create_tween()
	if _xp_view["rank_up"]:
		_fill.tween_property(_rank.bar, "value", _rank.bar.max_value, XP_FILL_SECONDS / 2.0)
		_fill.tween_callback(_enter_new_rank)
		_fill.tween_property(_rank.bar, "value", float(_xp_view["total"]), XP_FILL_SECONDS / 2.0)
	else:
		_fill.tween_property(_rank.bar, "value", float(_xp_view["total"]), XP_FILL_SECONDS)


## A bonus (Double XP) moved the total: the gain and the bar follow, settled at once.
func _on_xp_changed() -> void:
	if not _xp_shown or progression.xp() == _xp_view["total"]:
		return
	var table: PackedInt32Array = rank_xp if not rank_xp.is_empty() else _table()
	var gained: int = progression.xp() - int(_xp_view["old"])
	_xp_view = xp_view(progression.xp(), gained, table)
	_gained.text = tr(ResultText.XP_GAINED) % gained
	settle()


## Ends the fill at once (also what a test calls instead of waiting).
func settle() -> void:
	if not _xp_shown:
		return
	if _fill != null:
		_fill.kill()
	_enter_new_rank()
	_rank.bar.value = float(_xp_view["total"])


func _enter_new_rank() -> void:
	var gained: Dictionary = _def().highest_unlock(_xp_view["old_rank"], _xp_view["new_rank"])
	_show_rank(_xp_view["new_rank"], _xp_view["floor"], _xp_view["next"], _xp_view["total"], gained)
	_rank.bar.value = _xp_view["floor"]
	_rank_up.visible = _xp_view["rank_up"]


## Shows rank `rank`, which runs from `floor_xp` to `next_xp`, with `xp` earned and what the award
## opened (`gained`, or {}): its badges, names, numbers, bar range and line, always together.
func _show_rank(rank: int, floor_xp: int, next_xp: int, xp: int, gained: Dictionary = {}) -> void:
	_rank.show_rank(rank, floor_xp, next_xp, xp, progression.title, _def(), gained)


## The ranks' data file; an empty one when it cannot load, so the screen still shows.
func _def() -> ProgressionDef:
	var def: ProgressionDef = load(ProgressionScript.DEF_PATH) as ProgressionDef
	return def if def != null else ProgressionDef.new()


func _table() -> PackedInt32Array:
	return PackedInt32Array(_def().rank_xp)


## The rank (1 up) of `total` XP: the last rank whose start it has reached.
static func rank_at(total: int, table: PackedInt32Array) -> int:
	var found: int = 1
	for index: int in table.size():
		if total >= table[index]:
			found = index + 1
	return found


## The bar's numbers for a match that paid `gained` XP and left the player at `total`: the old and
## the new rank, the range of each (`from_*` before, `floor`/`next` after; equal at the top rank)
## and whether a rank was gained. Integers only.
static func xp_view(total: int, gained: int, table: PackedInt32Array) -> Dictionary:
	var old: int = maxi(0, total - gained)
	var old_rank: int = rank_at(old, table)
	var new_rank: int = rank_at(total, table)
	var last: int = table.size() - 1
	return {
		"old": old,
		"total": total,
		"old_rank": old_rank,
		"new_rank": new_rank,
		"rank_up": new_rank > old_rank,
		"from_floor": table[old_rank - 1] if last >= 0 else 0,
		"from_next": table[mini(old_rank, last)] if last >= 0 else 0,
		"floor": table[new_rank - 1] if last >= 0 else 0,
		"next": table[mini(new_rank, last)] if last >= 0 else 0,
		"top": new_rank > last,
	}


func _play_again() -> void:
	if _leaving:
		return
	if not _owns():
		DevRoutes.open_main_with(
			get_tree(),
			runner.scenario.resource_path,
			runner.opponents,
			runner.opponent_levels,
			runner.first_opponent
		)
		return
	_set_leaving(true, true)
	var error: Error = await flow.restart()
	if error != OK:  # Refused (busy, a bad setup): the buttons come back live.
		push_warning("ResultScreen: restart refused (%s)" % error_string(error))
	_set_leaving(false, true)


## NEXT MISSION: the flow starts the next mission of the chapter (as its row on the Missions screen
## would); a second tap while it runs does nothing.
func _next_mission() -> void:
	var def: MissionDef = flow.next_mission() if _owns() and not _leaving else null
	if def == null:
		return
	_set_leaving(true, false)
	var error: Error = await flow.start_mission(def)
	if error != OK:  # Refused (busy, a bad setup): the buttons come back live.
		push_warning("ResultScreen: next mission refused (%s)" % error_string(error))
	_set_leaving(false, false)


func _back() -> void:
	if _leaving:
		return
	if not _owns():
		DevRoutes.open(get_tree(), DevRoutes.DEV_MENU_SCENE)
		return
	_set_leaving(true, false)
	await flow.leave_match(_back_screen())
	_set_leaving(false, false)


## Where Back lands: a lesson (P544) returns to the Tutorial screen, a skirmish to the main menu
## (&""). Play again after a lesson still restarts the lesson.
func _back_screen() -> StringName:
	if _mission_id() != &"":
		return MenuRoutes.MISSIONS  # MISSIONS: back to the chapter's list.
	var setup: MatchSetup = flow.current_setup()
	return TutorialStart.RETURN_SCREEN if setup != null and setup.lesson_id != &"" else &""


## The mission the flow's match plays, or empty (a skirmish, a lesson, a dev-route match).
func _mission_id() -> StringName:
	var setup: MatchSetup = flow.current_setup() if _owns() else null
	return setup.mission_id if setup != null else &""


## The phone's Back button on the shown result is the Back button.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree():
		if not _leaving:
			back_requested.emit()
		_back()


## While the flow prepares the next match (it may wait for a late ad to close) both buttons are
## off; on the Play again path that button reads "STARTING…". `_pin_again` keeps its width at the
## wider of the two texts at all times, so the row does not move when the text changes.
func _set_leaving(leaving: bool, again_path: bool) -> void:
	_leaving = leaving
	if again_path:
		_again.text = tr(MapSelectText.STARTING) if leaving else _again_text()
	_again.disabled = leaving
	_back_button.disabled = leaving
	_next.disabled = leaving
	UiWait.hold(_again, leaving)
	UiWait.hold(_back_button, leaving)
	UiWait.hold(_next, leaving)


func _again_text() -> String:
	return tr(ResultText.RETRY if flow != null and _mission_id() != &"" else ResultText.PLAY_AGAIN)


## Pins the minimum width to the wider of the idle and the STARTING text (and the dp floor) with
## the current theme and scale, but never wider than the row can be: the inner safe width less the
## plate, the vertical scrollbar while it shows (its `visibility_changed` re-pins, since the flag
## is stale inside one emission), BACK's minimum and the gap. A longer text is
## trimmed with "…" instead of overflowing. BACK's floor is set here (its own `DpMinSize`'s
## `min_dp.x`, or `ROW_BUTTON_DP` without one, at the same dp as what it sets next), because PLAY
## AGAIN's `applied` fires before BACK's reset on a dp change; that is synchronous, so it needs no
## deferred call and nothing shows a frame late.
## Without a `DpMinSize` (the error state) the floor is `ROW_BUTTON_DP` itself and nothing re-pins
## on a turn; with one, it resets the minimum on a turn and emits `applied`, which re-pins it.
func _pin_again() -> void:
	# On a normal exit the bar's emission arrives while the screen is still in the tree; this only
	# catches one during teardown, after it has left.
	if not is_inside_tree():
		return
	var shown: String = _again.text
	var floor_px: float = UiScale.dp(ROW_BUTTON_DP.x)
	var wide: float = floor_px
	_again.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING  # Trimmed text has no minimum.
	_again.custom_minimum_size.x = floor_px
	for text: String in [_again_text(), tr(MapSelectText.STARTING)]:
		_again.text = text
		wide = maxf(wide, _again.get_combined_minimum_size().x)
	_again.text = shown
	var row: Control = _again.get_parent() as Control
	var inner: Rect2 = SafeAreaMargin.rect_inside(
		get_viewport().get_visible_rect(), SafeAreaMargin.DEFAULT_MARGIN_DP
	)
	var room: float = inner.size.x - _plate_px()
	var bar: VScrollBar = _scroll.get_v_scroll_bar() if _scroll != null else null
	if bar != null and bar.visible:
		room -= bar.get_combined_minimum_size().x
	var back_floor: Array[Node] = _back_button.find_children("*", "DpMinSize", false, false)
	var back_dp: float = (
		(back_floor[0] as DpMinSize).min_dp.x if back_floor.size() == 1 else ROW_BUTTON_DP.x
	)
	_back_button.custom_minimum_size.x = UiScale.dp(back_dp)
	room -= _back_button.get_combined_minimum_size().x + row.get_theme_constant("separation")
	if _next != null and _next.visible and _next.get_parent() == row:  # Sideways, beside them.
		room -= _next.get_combined_minimum_size().x + row.get_theme_constant("separation")
	_again.custom_minimum_size.x = clampf(wide, floor_px, maxf(floor_px, room))
	_again.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


## The width of the plate round the column: its margins and border.
func _plate_px() -> float:
	return panel.get_combined_minimum_size().x - column.get_combined_minimum_size().x
