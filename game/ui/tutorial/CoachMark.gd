class_name CoachMark
extends Control
## The tutorial's coach mark (plan row P542, ADR 0044 section 2, ADR 0048): a ring on the beat's
## anchor and a prompt card with Next (a read-only beat only) and Skip. Presentation only: it reads
## the `TutorialDirector`'s signals and calls its `next()` and `skip()`, and sends no Command.
##
## The card has a wide form (the dock at least `card_wide_dp` wide: the prompt left, a column right
## with the tab on top and Next under it) and a narrow one (a head row with the lesson's short title
## and the tab, then the prompt, then a foot row that shows only where it has a button). The tab
## (P589, ADR 0048 section 2) is one 48 dp button with the counter `n/N` and a chevron, at the
## dock's scope-side corner; a tap folds the card to it and opens it again. Every new beat opens
## the card and a stall opens it once; a turn keeps the choice and it is never saved. In a gap
## between beats the tab stays alone with the next number. Skip shows on a lesson's first card only.
##
## The card stands in `GuideDock`'s rect (P588, ADR 0048 section 1): one place, under the top row
## and clear of every part of the HUD, built from the HUD's own layout and stood again only when
## that changes (`_refresh_dock`). The search of P543g is gone: the card never moves for a ring.
## Where no dock has room (`GuideDock.has_room`) only the folded tab shows, in its own slot
## (`GuideDock.tab_slot`); a tap on it opens the card, which then overlays the HUD under the top
## row.
##
## Input: the node and the ring are `MOUSE_FILTER_IGNORE`, so a touch outside the card goes on to
## what is under it, and the gesture a beat asks for (a tap on the ring's unit, a drag, a pinch) is
## never taken. The card's body is `STOP`, so a tap on the prompt is not a map tap (no stray move
## or deselect), except where the ring meets the card (it turns see-through, ADR 0048 section 3)
## and over a modal (the pause menu), where the body lets every touch through. Next, Skip and the
## tab always stop.
##
## The ring is on a HUD control found by node name under `hud_root` (`anchor_control`), or on a
## world tile projected through the camera (`anchor_tile`); a tile off the screen pins the ring to
## the nearest edge of the safe rect. A control that is missing or hidden gives a card alone. All
## positions are global (screen) px, so the mark works under any parent.
## When the beat is `stalled()` the card shows a hint line and the ring turns amber and doubles (a
## shape change as well as a colour). The ring blinks unless `reduced` (the Reduced effects
## switch): then there is no Tween at all.
## Looks come from `theme.tres`: PauseCard (GuideCardThrough while see-through), PauseButton,
## PausePrimary and PauseMuted for the card, GuideTokens for the ring. No colour literal.

## The foot of an icon-over-word button that holds its word (the hand leaves it uncovered).
const BUTTON_WORD_SHARE: float = 0.4
const RING_LINE_DP: float = 3.0
const RING_GROW_DP: float = GuideRing.RING_GROW_DP
const REDUCED_LINE_DP: float = 1.0  ## Reduced effects: a steady frame, this much thicker.
const PILL_STEP_DP: float = 8.0  ## The pill width is read in steps of this.
const FIND_EVERY: int = GuideLookup.FIND_EVERY
const CARD_VARIATION: StringName = &"PauseCard"
const THROUGH_VARIATION: StringName = &"GuideCardThrough"
const THEME_PATH: String = "res://game/ui/theme.tres"
const THROUGH_BAND_DP: float = GuideUnitAnchor.THROUGH_BAND_DP  ## A ring clears the card by this.
## Drawn above every other control of the layer, the pause menu included, whatever order the mark
## was added in: the card that asks for Resume must be seen over the open menu.
const Z_ABOVE_MODALS: int = 100

var director: TutorialDirector
var camera: RtsCamera
## The node under which the anchor controls are looked up by name.
var hud_root: Node
## What a `UNIT` step reads (ADR 0048 section 13.3): the match's runner and its two unit layers.
var runner: MatchRunner
var ground_layer: UnitLayer
var air_layer: AirLayer
## The placement buttons' node (the card keeps clear of it); found under the HUD when not set.
var ghost: Control = null  ## A `GhostControls`: anything with `button_rects(out)`.
## The Board, Unload and Mine buttons' node, kept clear of the same way; found when not set.
var carry: Control = null  ## A `CarryControls`: anything with `button_rects(out)`.
## The left-handed layout (ADR 0025 section 14): the dock flips with the HUD. Not wired in the game
## yet, as with the command bar's own flag.
var mirror: bool = false
## Every number of the blink (ADR 0048 section 7); a test may swap a copy in.
var settings: GuideSettingsDef = preload("res://data/tutorial/guide_settings.tres"):
	set(value):
		settings = value
		_dock_key = -1  # The dock reads the card's size cap.
		_restart_blink()
## Reduced effects: a steady frame, no Tween. `_ready` adds the player switch; tests may set it.
var reduced: bool = false:
	set(value):
		reduced = value
		_restart_blink()

var _ring: Control
var _gesture: GestureHint  ## The hand (ADR 0048 section 6), drawn above the card and the ring.
var _gesture_plan: GuideHintPlan = GuideHintPlan.new()
var _gesture_box: Rect2 = Rect2()  ## What the hand draws, with its margin (see-through test).
var _gesture_aim: TutorialLeadInDef = null
var _words_target: Control = null  ## The target `_word_labels` were listed for.
var _word_labels: Array[Control] = []
var _keep_clear: Array[Rect2] = []  ## Reused: the pointed item card's words the hand leaves be.
var _dock_rects: Dictionary[StringName, Rect2] = {}
var _field: GuideFieldCache = GuideFieldCache.new()
var _field_of: Callable = _field_point
var _fit: GuideCardFit = GuideCardFit.new()
var _card: PanelContainer
var _number: int = 0  ## The beat on show (1-based; in a gap the next one) and the lesson's count.
var _total: int = 0
var _open: bool = true  ## The card is unfolded (the player's choice within a beat, never saved).
var _arm_open: bool = false  ## A new beat or a stall: the next layout unfolds the card.
var _roomy: bool = true  ## The last dock had room.
var _gap: bool = false  ## Between two beats: the tab shows alone with the next number.
var _beat: TutorialBeatDef = null
var _aim: TutorialLeadInDef = null  ## The step of the chain the ring is on (ADR 0048 section 5).
var _fallback: TutorialLeadInDef = null  ## The beat's own anchor as a step: no director.
var _target: Control = null
var _blink: Tween = null
var _blink_alpha: float = 1.0  ## The frame's opacity now.
var _own_theme: bool = false
var _dp: float = 1.0  ## The metrics, read by `_measure` on a resize and never per frame.
var _view: Vector2 = Vector2.ZERO
var _safe_rect: Rect2 = Rect2()
var _room: Rect2 = Rect2()  ## The safe rect below the top HUD row: where the card may stand.
var _ring_now: Rect2 = Rect2()  ## What the last `_update` laid out.
var _stalled_now: bool = false
var _can_next_now: bool = false
var _size_now: Vector2 = Vector2.ZERO
var _laid_target: Control = null  ## The target the card was last laid out for.
var _points: PackedVector2Array = PackedVector2Array()  ## The tile ring, about its centre.
var _points_for: Vector2 = Vector2.ZERO
var _dirty: bool = true
var _again: int = 0  ## Layouts still to make for the change in hand.
## The hand's box moved once during this change's layouts and added its own; a box that keeps
## alternating with the card's foot adds no more, so the layouts end.
var _hand_rearmed: bool = false
var _card_box: Rect2 = Rect2()  ## The card as last laid out, global px (empty: not shown).
var _through_now: bool = false  ## The card is see-through: the ring meets it.
var _modal_now: bool = false  ## The target is in a modal: the card's body takes no touch.
## The card stands over the modal's own text (no free room found): its plate stays opaque.
var _opaque: bool = false
var _stood_in: Rect2 = Rect2()  ## The dock `_dock_over_modal` gave the last layout.
var _dock: Rect2 = Rect2()  ## `GuideDock.place` for the layout in force (empty: no room).
var _tab_slot: Rect2 = Rect2()  ## `GuideDock.tab_slot`: where the folded tab stands.
var _dock_key: int = -1  ## What the dock was built from, packed; -1 forces the first.
var _dock_band: Rect2 = Rect2()
var _shown: HudCorners.Shown = HudCorners.Shown.new()  ## Reused: filled from `HudState` each look.
var _columns: GroupColumn = null
var _build: BuildButton = null
var _pill: EconomyPill = null
var _next_hud: int = 0
var _lookup: GuideLookup = GuideLookup.new()
var _next_ghost: int = 0
var _avoid: Array[Rect2] = []  ## The placement buttons that show now.
var _avoid_seen: Array[Rect2] = []  ## What the last layout was made for.
var _recentre: bool = false  ## A beat began: the next look eases the camera to a subject.
var _skip_near: bool = false  ## Skip stood too near a placement button: hidden meanwhile.
var _unit: GuideUnitAnchor = GuideUnitAnchor.new()
var _tab: GuideTab
var _buttons: Array[Rect2] = []  ## Reused: the visible card buttons' rects, for the unit anchor.
var _button_nodes: Array[Control] = []  ## Next, Skip and the tab, filled once.


func _ready() -> void:
	z_index = Z_ABOVE_MODALS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reduced = reduced or MenuPrefs.reduced_effects()
	_fit.build(CARD_VARIATION)
	_card = _fit.card
	add_child(_card)
	_fit.next.pressed.connect(_on_next)
	_fit.skip.pressed.connect(_on_skip)
	_tab = GuideTab.new()
	_tab.pressed.connect(_on_tab)
	add_child(_tab)
	_ring = Control.new()  # Drawn above the card, so a see-through card shows it (section 3).
	_ring.name = "Ring"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_gesture = GestureHint.new()
	_gesture.name = "GestureHint"
	_gesture.visible = false
	add_child(_gesture)
	get_viewport().size_changed.connect(_apply_metrics)
	_apply_metrics()
	visible = false
	set_process(false)
	if director != null:
		bind(director)
	var on: TutorialBeatDef = _beat
	if on == null and director != null:
		on = director.current
	if on != null:
		show_beat(on)


## Follows `new_director`'s beats; the old one's are let go and its card is put away.
func bind(new_director: TutorialDirector) -> void:
	if director != null and director != new_director:
		_unbind()
		hide_mark()
	director = new_director
	if director == null:
		return
	if not director.beat_shown.is_connected(show_beat):
		director.beat_shown.connect(show_beat)
		director.target_changed.connect(_on_target_changed)
		director.beat_done.connect(_on_beat_done)
		director.lesson_done.connect(_on_lesson_over)
		director.lesson_skipped.connect(_on_lesson_over)
	if _ring != null and director.current != null:
		show_beat(director.current)


## Puts the prompt of `beat` up (when the mark is not yet in the tree, as soon as it is).
func show_beat(beat: TutorialBeatDef) -> void:
	_beat = beat
	_fallback = TutorialChain.final_step(beat)
	_aim = null
	_sync_aim()
	_recentre = true
	if _ring == null:
		return
	_lookup.rescan()
	_gap = false
	_arm_open = true
	_dirty = true
	_measure()
	_number = director.progress().x + 1 if director != null else 1
	_total = director.progress().y if director != null else 1
	_fit.title.text = tr(String(director.lesson.title_key)) if _lesson_known() else ""
	_tab.counter.text = "%d/%d" % [_number, _total]
	_fit.prompt.text = tr(String(beat.prompt_key))
	if _fit.scroll.scroll_vertical != 0:
		_fit.scroll.scroll_vertical = 0
	visible = true
	set_process(true)
	_update()


func hide_mark() -> void:
	_gap = false
	_beat = null
	_aim = null
	_target = null
	_ring_now = Rect2()
	_clear_gesture()
	visible = false
	if _ring != null:
		set_process(false)
	_stop_blink()


## Between two beats: nothing but the tab, with the next beat's number (ADR 0048 section 2).
func _show_gap() -> void:
	_beat = null
	_aim = null
	_target = null
	_ring_now = Rect2()
	_clear_gesture()
	_gap = true
	_number = director.progress().x + 1
	_total = director.progress().y
	_tab.counter.text = "%d/%d" % [_number, _total]
	_stop_blink()
	_ring.queue_redraw()
	_dirty = true
	visible = true
	set_process(true)
	_measure()
	_update()


func _lesson_known() -> bool:
	return director != null and director.lesson != null


## The counter on the tab: "n/N" (an empty string: no tab text yet).
func counter_text() -> String:
	return _tab.counter.text


## Whether the card is unfolded (false: only the tab shows, or nothing in a covered state).
func card_open() -> bool:
	return _card.visible


## The control the ring is on (null: no control beat, or none found or shown).
func target_control() -> Control:
	return _target if is_instance_valid(_target) else null


## The ring's rect in screen px, as of the last frame (an empty rect: no ring).
func ring_rect() -> Rect2:
	return _ring_now


## The card's rect in screen px.
func card_rect() -> Rect2:
	return Rect2(_card.global_position, _card.size)


## The dock the card stands in (an empty rect: no room, the card is folded to its tab). Over a
## modal it is the room the card was laid in (the menu's free room, row 113).
func dock_rect() -> Rect2:
	return _stood_in if _modal_now else _dock


## The folded tab's rect in screen px (an empty rect: it does not show).
func tab_rect() -> Rect2:
	return Rect2(_tab.global_position, _tab.size) if _tab.is_visible_in_tree() else Rect2()


## Whether the card is see-through now: the ring meets it (ADR 0048 section 3).
func see_through() -> bool:
	return _through_now


## The frame's opacity now: 1.0 steady, else eased between the low alpha and 1.0.
func ring_alpha() -> float:
	return _blink_alpha


## The frame's line, px: Reduced effects makes it 1 dp thicker.
func ring_line_px() -> float:
	return (RING_LINE_DP + (REDUCED_LINE_DP if reduced else 0.0)) * _dp


## The frame's colour now (the blink's opacity in its alpha) and how many rings it draws.
func ring_tone() -> Color:
	var tone: Color = get_theme_color(&"ring_stalled" if _stalled_now else &"ring", &"GuideTokens")
	tone.a *= _blink_alpha
	return tone


func ring_count() -> int:
	return 2 if _stalled_now else 1


func ring_blinking() -> bool:
	return _blink != null and _blink.is_valid()


## The resolver of a `UNIT` step (ADR 0048 section 13.3): `unit_id` (-1 for none), `point` (INF for
## none) and `in_field`, for the bot and the sweep. It holds nothing on other steps.
func unit_anchor() -> GuideUnitAnchor:
	return _unit


## The height of the top HUD row, dp, that the card keeps clear of (ADR 0025 section 2): the scope
## (56, taller than the pill and the toast) and a gap; upright the toast's slot under the pill and
## the scope as well.
static func top_row_dp(portrait: bool) -> float:
	var row: float = HudCorners.SCOPE_DP + HudCorners.GAP_DP
	if portrait:
		row += HudCorners.TOAST_H_DP + HudCorners.GAP_DP
	return row


## The dock and the folded tab's slot, again when what they are built from changed: the screen (a
## resize or turn calls `_apply_metrics`, which clears the key), the unfolds of `HudState` (drawer,
## full map, the command bar's slot, width and height: what its `changed` signal reports, read
## here as the key so a change the signal does not name is seen too), the group column's count,
## the strike button, the aim, the Ready chip, the pill's width and an ad band. A pure function of
## `GuideDock`, so nothing is searched. Returns whether it stood them again.
func _refresh_dock() -> bool:
	_find_hud()
	var shown: HudCorners.Shown = _shown
	shown.drawer = false
	shown.map = false
	shown.card = false
	shown.bar = false
	shown.bar_width = 0.0
	shown.bar_tall = true
	var hud: HudState = director.hud if director != null else null
	if hud != null:
		hud.fill(shown)
		hud.fill_bar(shown)
	var portrait: bool = HudLayout.is_portrait()
	var aim: StrikeAim = director.strike_aim if director != null else null
	var groups: int = _columns.item_count() if is_instance_valid(_columns) else 1
	var ready: bool = is_instance_valid(_build) and _build.ready_type >= 0
	var pill: int = ceili(_pill.size.x / _dp / PILL_STEP_DP) if is_instance_valid(_pill) else 0
	var band: Rect2 = _ad_band()
	var flags: int = (
		int(portrait)
		| int(shown.map) << 1
		| int(shown.drawer) << 2
		| int(aim != null and aim.owned) << 3
		| int(aim != null and aim.active) << 4
		| int(ready) << 5
		| int(shown.bar) << 6
		| int(shown.bar_tall) << 7
	)
	var key: int = (
		flags | groups << 8 | roundi(shown.bar_width) << 16 | int(mirror) << 30 | pill << 32
	)
	if key == _dock_key and band == _dock_band:
		return false
	_dock_key = key
	_dock_band = band
	var dock_shown: HudCorners.Shown = GuideDock.shown_for_dock(
		portrait,
		shown.map,
		shown.drawer,
		groups,
		aim != null and aim.owned,
		ready,
		aim != null and aim.active,
		shown.bar,
		shown.bar_tall
	)
	dock_shown.bar_width = shown.bar_width
	dock_shown.pill_width = pill * PILL_STEP_DP
	var rects: Dictionary[StringName, Rect2] = GuideDock.hud_for_dock(
		_safe_rect, portrait, _dp, mirror, dock_shown
	)
	if band.has_area():
		rects[GuideDock.AD_BAND] = band
	_dock_rects = rects
	_field.stale()
	var values: Dictionary[StringName, float] = {
		GuideDock.MAX_WIDTH_KEY: settings.card_max_width_dp,
		GuideDock.MAX_HEIGHT_KEY: float(settings.card_max_height_pct),
	}
	_dock = GuideDock.place(_safe_rect, portrait, _dp, mirror, rects, values)
	_tab_slot = GuideDock.tab_slot(_safe_rect, _dp, mirror, rects)
	var roomy: bool = GuideDock.has_room(_dock, _dp)
	if roomy != _roomy:
		_roomy = roomy
		_arm_open = true  # Room came or went: the card opens where it fits (below).
	_open = _open and roomy  # With no room the card stays folded until the layout changes.
	return true


## Looks for the HUD parts the dock reads (the group column, BUILD, the pill) while one is missing,
## every `FIND_EVERY` frames.
func _find_hud() -> void:
	if hud_root == null:
		return
	if is_instance_valid(_columns) and is_instance_valid(_build) and is_instance_valid(_pill):
		return
	var frame: int = Engine.get_process_frames()
	if frame < _next_hud:
		return
	_next_hud = frame + FIND_EVERY
	_columns = _first(GroupColumn) as GroupColumn
	_build = _first(BuildButton) as BuildButton
	_pill = _first(EconomyPill) as EconomyPill


## The placement and carry buttons' rects now; a change lays the card out again (the card folds or
## moves off them, and Skip is judged anew).
func _read_placement() -> void:
	if (not is_instance_valid(ghost) or not is_instance_valid(carry)) and hud_root != null:
		var frame: int = Engine.get_process_frames()
		if frame >= _next_ghost:
			_next_ghost = frame + FIND_EVERY
			if not is_instance_valid(ghost):
				ghost = _first(GhostControls) as Control
			if not is_instance_valid(carry):
				carry = _first(CarryControls) as Control
	_avoid.clear()
	for buttons: Variant in [ghost, carry]:  # Untyped: a freed node must not be cast.
		if is_instance_valid(buttons):
			(buttons as Object).call(&"button_rects", _avoid)
	if _avoid != _avoid_seen:
		_avoid_seen.assign(_avoid)
		_skip_near = false
		_dirty = true


func _first(type: Script) -> Node:
	for node: Node in hud_root.find_children("*", type.get_global_name(), true, false):
		return node
	return null


## The modal (a ModalFrame, as the pause menu is) that holds the target, else null.
func _modal_of(node: Node) -> Node:
	while node != null and not node is ModalFrame:
		node = node.get_parent()
	return node


## The visible rect of the ad band of the scope the target is in (the modal, else the HUD).
func _ad_band() -> Rect2:
	var modal: Node = _modal_of(_target)
	return _lookup.ad_band(modal if modal != null else hud_root, hud_root, _view)


## `control`'s rect as the player sees it: cut by the scroll areas it stands in and by the screen.
func _visible_rect(control: Control) -> Rect2:
	return GuideRing.visible_rect(control, hud_root, _view)


## Whether the mark must stand down for a visible modal that does not hold the target.
func _covered() -> bool:
	return GuideLookup.covered(get_parent(), self, _target)


func _process(_delta: float) -> void:
	_update()


## One look at the beat: the ring's box, the dock and the card's state; the card is laid out only on
## a change (a new beat, the dock, the buttons that show, the ring meeting or leaving the card).
func _update() -> void:
	if (_beat == null and not _gap) or not is_inside_tree():
		return
	if not is_instance_valid(_target):
		_target = null  # Freed with its HUD: never passed on.
	_sync_aim()
	_resolve_target()
	var covered: bool = _covered()
	if covered == visible:  # The state changed: a hidden mark draws nothing and takes no touch.
		visible = not covered
		_dirty = true
		if covered:
			_stop_blink()
	if covered:
		return
	var docked: bool = _refresh_dock()
	_read_placement()
	_buttons.clear()
	if _button_nodes.is_empty():
		_button_nodes.assign([_fit.next, _fit.skip, _tab])
	for button: Control in _button_nodes:
		# A visible but transparent or folded button still takes touches, so it counts.
		var box: Rect2 = button.get_global_rect()
		if button.is_visible_in_tree() and box.size.x > 0.0 and box.size.y > 0.0:
			_buttons.append(box)
	_unit.update(
		_aim, runner, camera, ground_layer, air_layer, _safe_rect, _dp, _dock_rects, _buttons
	)
	_recentre_at_start()
	var ring: Rect2 = _ring_box()
	_update_gesture(ring)
	var stalled: bool = director != null and director.stalled() and not director.can_next()
	var can_next: bool = director != null and director.can_next()
	var modal: bool = _modal_of(_target) != null
	if stalled and not _stalled_now:
		_arm_open = true  # The hint line is new: open the card once.
	var reshaped: bool = (
		_dirty
		or docked
		or stalled != _stalled_now
		or can_next != _can_next_now
		or modal != _modal_now
		or size != _size_now
		or _target != _laid_target
	)
	if not reshaped and _again == 0:
		_move_ring(ring)  # Only the ring moved, or nothing: the card is not laid out again.
		return
	if reshaped:
		_again = 2  # A label shapes its wrapped text a frame after its width changes: look twice.
		_hand_rearmed = false
	_dirty = false
	_ring_now = ring
	_stalled_now = stalled
	_can_next_now = can_next
	_modal_now = modal
	_size_now = size
	_laid_target = _target  # A new target (another modal button) lays the card out again.
	_fit.next.visible = can_next
	_fit.skip.visible = _first_card()
	_fit.hint.visible = stalled
	_ring.global_position = Vector2.ZERO
	_ring.size = _view
	_show_ring()
	var hand: Rect2 = _gesture_box
	_layout_card(ring)
	_update_gesture(ring)  # Again: the card's box stands now.
	if _gesture_box != hand and not _hand_rearmed:
		_hand_rearmed = true
		_again = 3
	_again -= 1


## The ring's look for `_ring_now`: its points, a redraw and the blink.
func _show_ring() -> void:
	var ring: Rect2 = _ring_now
	if ring.size != _points_for:
		_points_for = ring.size
		_points = GuideRing.ellipse(ring.size * 0.5)
	_ring.queue_redraw()
	if ring.has_area():
		_start_blink()
	else:
		_stop_blink()


## A frame with no reshape (ADR 0048 section 13.5): a moved ring redraws and the hand was replanned;
## the card turns see-through or back by its theme variation and mouse filters alone.
func _move_ring(ring: Rect2) -> void:
	if ring != _ring_now:
		_ring_now = ring
		_show_ring()
	var through: bool = _meets(ring) and not _opaque
	if through != _through_now:
		_set_through(through)


## Whether the ring meets the card as laid out last (ADR 0048 section 3). A unit's ring turns the
## card back only once it clears it by `THROUGH_BAND_DP`, so a unit along its edge does not
## flicker. The ring already stands 6 dp outside its control, and the dock stands 8 dp from every
## HUD part, so a HUD neighbour never meets the card; a tile, a modal's button or the ghost's check
## mark can.
func _meets(ring: Rect2) -> bool:
	if not _card.visible:
		return false
	var band: float = 0.0
	if _through_now and _aim != null and _aim.anchor == TutorialBeatDef.Anchor.UNIT:
		band = THROUGH_BAND_DP * _dp
	return (
		(ring.has_area() and _card_box.intersects(ring.grow(band)))
		or _card_box.intersects(_gesture_box)
	)


## Stands the card in the dock, or on the folded tab's slot when the dock has no room (ADR 0048
## section 1): the tab shows alone; a tap on it opens the card, which then may overlay the HUD
## under the top row. Where the ring meets the card the card turns see-through and its body takes
## no touch (section 3); over a modal its body never takes one. Next, Skip and the tab always do.
func _layout_card(ring: Rect2) -> void:
	var roomy: bool = GuideDock.has_room(_dock, _dp)
	var slotted: bool = not roomy and _tab_slot.has_area()
	if _arm_open:
		_arm_open = false
		_open = roomy  # A new beat or a stall opens the card; with no room only the tab shows.
	_tab.visible = roomy or slotted
	var dock: Rect2 = _dock_over_modal(roomy)
	_stood_in = dock
	_tab.place(roomy, dock, _tab_slot, mirror, _dp)
	_tab.show_open(_open)
	var shown: bool = not _gap and (_open or not _tab.visible)
	_card.visible = shown
	if not shown:
		_card_box = Rect2()
		_through_now = false
		return
	var stand: Rect2 = dock
	if not roomy:
		var width: float = minf(settings.card_max_width_dp * _dp, _room.size.x)
		stand = Rect2(
			_room.position + Vector2((_room.size.x - width) * 0.5, 0.0),
			Vector2(width, _room.size.y)
		)
	_fit.skip.visible = _first_card() and not _modal_now and not _skip_near  # The menu has Leave.
	_fit.fit(stand.size.x, stand.size.y, _dp, mirror, settings, _modal_now and not _opaque)
	var spot: Rect2 = GuideCardClear.place(_card.size, stand, _avoid, _dp, mirror)
	if not spot.has_area() and _tab.visible:  # No place clear of the buttons: only the tab shows.
		_card.visible = false
		_card_box = Rect2()
		_through_now = false
		return
	var at: Vector2 = spot.position if spot.has_area() else stand.position
	_card.global_position = at
	_card_box = Rect2(at, _card.size)
	if (
		_fit.skip.visible
		and not _avoid.is_empty()
		and GuideCardClear.skip_too_near(_skip_box(), _avoid, _dp)
	):
		_skip_near = true  # A tap on the check mark must never reach Skip: hide it.
		_fit.skip.visible = false
		_dirty = true
	_set_through(_meets(ring))
	if _modal_now and _fit.next.visible and _touches_modal(_modal_of(_target)):
		_fit.next.visible = false  # Next shows over a modal only where it clears every button of it.
	if not roomy:
		_tab.place(false, _dock, _tab_slot, mirror, _dp)


## The dock the card stands in over a modal: the free room `_free_dock` finds (row 113), else
## `_dock`, cut over a modal so the card ends 8 dp before the first of
## the modal's buttons that reach into it, while the cut keeps room for the card (NS20: the pause
## menu's RESUME stands under the dock's scope-side corner sideways). The tab always takes touches
## and the prompt would run into the button's word, so the card stays off the menu where it can;
## where the cut has no room it stands in the whole dock, see-through over the button.
func _dock_over_modal(roomy: bool) -> Rect2:
	var modal: Node = _modal_of(_target) if _modal_now else null
	_opaque = modal != null
	if modal == null or not roomy:
		return _dock
	var free: Rect2 = _free_dock(modal)
	if free.has_area():
		_opaque = false  # Nothing of the menu lies under the card: it keeps its look.
		return free
	var gap: float = 8.0 * _dp
	var start: float = _dock.position.x
	var end: float = _dock.end.x
	var band: Rect2 = _dock.grow(gap)
	for node: Node in modal.find_children("*", "BaseButton", true, false):
		var button: Control = node as Control
		var box: Rect2 = button.get_global_rect()
		if not button.is_visible_in_tree() or not band.intersects(box):
			continue
		if mirror:
			start = maxf(start, box.end.x + gap)
		else:
			end = minf(end, box.position.x - gap)
	var cut: Rect2 = Rect2(start, _dock.position.y, end - start, _dock.size.y)
	return cut if GuideDock.has_room(cut, _dp) else _dock


## Row 113 (option B): the room for the card over a modal, found from the measured rects of its
## visible buttons, labels and text panels (the scrim that fills the view is no part) and the ad
## band: the largest empty rect of the safe rect, 8 dp from each of them, in which the prompt
## shows without scrolling. Empty where none fits: the card then stays in its dock on the opaque
## plate (`_opaque`).
func _free_dock(modal: Node) -> Rect2:
	var taken: Array[Rect2] = GuideFreeRect.taken(modal, Rect2(Vector2.ZERO, _view), _visible_rect)
	var band: Rect2 = _ad_band()
	if band.has_area():
		taken.append(band.grow(8.0 * _dp))
	var cap: Vector2 = Vector2(
		settings.card_max_width_dp * _dp, _safe_rect.size.y * settings.card_max_height_pct / 100.0
	)
	var least: Vector2 = Vector2.ONE * GuideDock.MIN_DP * _dp
	var free: Rect2 = GuideFreeRect.find(_safe_rect, taken, 8.0 * _dp, cap, least, mirror)
	if not free.has_area():
		return free
	_fit.skip.visible = false  # Over a modal Skip is hidden.
	_fit.fit(free.size.x, free.size.y, _dp, mirror, settings, true)
	var shown: float = _fit.scroll.custom_minimum_size.y
	var scrolls: bool = shown < _fit.content.get_combined_minimum_size().y - 0.5
	return Rect2() if scrolls or _fit.card.size.y > free.size.y + 0.5 else free


## The card's look and touch for see-through or not: the variation and the mouse filters only.
## Over the modal's own text it never is see-through (`_opaque`).
func _set_through(through: bool) -> void:
	_through_now = through and not _opaque
	_card.theme_type_variation = THROUGH_VARIATION if _through_now else CARD_VARIATION
	var filter: Control.MouseFilter = (
		Control.MOUSE_FILTER_IGNORE if through or _modal_now else Control.MOUSE_FILTER_STOP
	)
	_card.mouse_filter = filter
	_fit.scroll.mouse_filter = filter


## Skip shows only on a lesson's first card (ADR 0048 section 2, answer 4).
func _first_card() -> bool:
	return director != null and not _gap and director.progress().x == 0


## Skip's rect where the layout in hand puts it (the card at `_card.global_position`).
func _skip_box() -> Rect2:
	return Rect2(_fit.skip.global_position, _fit.skip.size)


## Whether the card's visible Next is under 8 dp from a visible button of `modal`.
func _touches_modal(modal: Node) -> bool:
	return GuideLookup.touches(Rect2(_fit.next.global_position, _fit.next.size), modal, _dp)


func _on_tab() -> void:
	_open = not _open
	_dirty = true
	_update()


## Whether the prompt is longer than its area and scrolls (the dock is too short for it).
func prompt_scrolls() -> bool:
	return _fit.scroll.get_v_scroll_bar().max_value > _fit.scroll.get_v_scroll_bar().page + 0.5


## Plays the hand where `GuideHintPlan` puts it (ADR 0048 section 6) and keeps its box for the
## see-through test. A new gesture or step starts its loop again.
func _update_gesture(ring: Rect2) -> void:
	if _gesture == null:
		return
	var lead: bool = _beat != null and _beat.lead_in.has(_aim)
	var plan: GuideHintPlan = _gesture_plan
	_keep_clear.clear()
	if _aim != null and is_instance_valid(_target):
		if _target != _words_target:
			_words_target = _target
			_word_labels.clear()
			for node: Node in _target.find_children("*", "Label", true, false):
				_word_labels.append(node as Control)
		_words_of(_target, _word_labels, _keep_clear)
		_clip_words(_keep_clear, ring.grow(-GuideRing.RING_GROW_DP * _dp))
	plan.keep_clear = _keep_clear
	plan.resolve(_beat, _aim, lead, ring, camera, _field_of, _safe_rect, _dp, settings, _unit)
	_gesture_box = plan.bounds
	var shown: bool = plan.kind != TutorialBeatDef.Gesture.NONE
	_gesture.visible = shown
	if not shown:
		return
	# Every beat has its own step object (`TutorialChain.final_step`), so a new beat with no
	# anchor and the same gesture still restarts the loop.
	var again: bool = plan.kind != _gesture.kind or _aim != _gesture_aim
	_gesture_aim = _aim
	if _gesture.settings != settings:
		_gesture.settings = settings
	_gesture.reduced = reduced
	_gesture.kind = plan.kind
	_gesture.vector_dp = plan.vector_dp
	_gesture.flip_x = plan.flip_x
	_gesture.flip_y = plan.flip_y
	_gesture.size = Vector2.ONE * settings.hint_size_dp * _dp
	_gesture.global_position = plan.point - _gesture.size * 0.5
	if again:
		_gesture.restart()


## What the hand leaves readable on `target`, appended to `out` (global px): an item card's words
## (`ItemTile.readable_rects`), else every label that shows inside it (the strike button's time or
## "Ready") and the lower share of a button that shows an icon over its own word (the Ready chip).
## `labels` is `target`'s label list, made once per target.
static func _words_of(target: Control, labels: Array[Control], out: Array[Rect2]) -> void:
	var tile: ItemTile = target as ItemTile
	if tile != null:
		tile.readable_rects(out)
		return
	for label: Control in labels:
		if is_instance_valid(label) and label.is_visible_in_tree():
			out.append(label.get_global_rect())
	var button: Button = target as Button
	if button != null and button.icon != null and not button.text.is_empty():
		var box: Rect2 = button.get_global_rect()
		var share: float = BUTTON_WORD_SHARE
		var foot: Vector2 = Vector2(0.0, box.size.y * (1.0 - share))
		out.append(Rect2(box.position + foot, box.size * Vector2(1.0, share)))


## Cuts `words` to `shown`, the part of the target the player sees (a card partly scrolled out
## of its list), and drops a word wholly out of it: only words that show are kept readable.
static func _clip_words(words: Array[Rect2], shown: Rect2) -> void:
	for index: int in range(words.size() - 1, -1, -1):
		var part: Rect2 = words[index].intersection(shown)
		if part.has_area():
			words[index] = part
		else:
			words.remove_at(index)


## The free field's point, made again only when the dock or the card's foot changed.
func _field_point() -> Vector2:
	var foot: float = -1.0  # The dock's foot; with no room, the card's.
	if not GuideDock.has_room(_dock, _dp) and _card_box.has_area():
		foot = _card_box.end.y
	return _field.point(_safe_rect, _dock, _dock_rects, foot)


func _clear_gesture() -> void:
	_gesture_box = Rect2()
	_gesture_aim = null
	if _gesture != null:
		_gesture.visible = false


## The hand's plan for the frame (kind, point, bounds).
func gesture_plan() -> GuideHintPlan:
	return _gesture_plan


## At a beat's start only: ease the camera to the step's tile or unit when it is off the screen
## (`GuideRecentre`). Never again during the beat, so a pan of the player's own is not fought.
func _recentre_at_start() -> void:
	if not _recentre:
		return
	_recentre = false
	var world: Vector2 = GuideRecentre.target(_beat, _aim, camera, _unit, _safe_rect)
	if world == Vector2.INF:
		return
	camera.ease_to(world, 0 if reduced else settings.recentre_ms)


## The ring's box for the active step (`GuideRing.box`). Pure: it reads `_target`, never looks.
func _ring_box() -> Rect2:
	if _beat == null:
		return Rect2()
	return GuideRing.box(_aim, _target, camera, hud_root, _view, _safe_rect, _dp, _unit)


## Takes the active step of the director's chain (the beat's own anchor with no director).
func _sync_aim() -> void:
	var want: TutorialLeadInDef = null
	if _beat != null:
		if director != null and director.current == _beat:
			want = director.active_target()
		if want == null:
			want = _fallback
	if want == _aim:
		return
	_aim = want
	_target = null
	_lookup.reset_step()
	_dirty = true


## The director moved the chain on: look for the new step's control now, not at the next find.
func _on_target_changed(_step: TutorialLeadInDef) -> void:
	_sync_aim()
	if _ring != null:
		_update()


func _resolve_target() -> void:
	_target = _lookup.find(_aim, hud_root, _target)
	_lookup.reveal(_target as ItemTile)


func _draw_ring() -> void:
	if not _ring_now.has_area() or _aim == null:
		return
	var tone: Color = ring_tone()
	var line: float = ring_line_px()
	var centre: Vector2 = _ring_now.get_center()
	var half: Vector2 = _ring_now.size * 0.5
	for turn: int in ring_count():  # Stalled: a second, outer ring.
		var grow: float = line * 2.0 * turn
		if _aim.anchor == TutorialBeatDef.Anchor.CONTROL:
			_ring.draw_rect(_ring_now.grow(grow).intersection(_safe_rect), tone, false, line)
		else:
			_ring.draw_set_transform(centre, 0.0, (half + Vector2(grow, grow)) / half)
			_ring.draw_polyline(_points, tone, line, true)
			_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _start_blink() -> void:
	if reduced or ring_blinking() or settings.blink_period_ms <= 0:
		return
	var low: float = settings.blink_low_alpha_pct / 100.0
	var half: float = settings.blink_period_ms / 2000.0
	_blink = create_tween().set_loops()
	_blink.tween_method(_set_blink, 1.0, low, half).set_trans(Tween.TRANS_SINE)
	_blink.tween_method(_set_blink, low, 1.0, half).set_trans(Tween.TRANS_SINE)


## A changed switch or settings kills the Tween; the next look makes the right one.
func _restart_blink() -> void:
	_stop_blink()
	if _ring != null and _beat != null and is_inside_tree():
		_dirty = true
		_update()


func _set_blink(value: float) -> void:
	_blink_alpha = value
	_ring.queue_redraw()


func _stop_blink() -> void:
	if _blink != null:
		_blink.kill()
		_blink = null
	_blink_alpha = 1.0


## Reads the dp, the screen and the safe rect: a resize does it, never a frame.
func _measure() -> void:
	_dp = UiScale.base_px_per_dp()
	var full: Rect2 = get_viewport().get_visible_rect()
	_view = full.size
	_safe_rect = SafeAreaMargin.rect_inside(full, SafeAreaMargin.DEFAULT_MARGIN_DP)
	var top: float = minf(top_row_dp(HudLayout.is_portrait()) * _dp, _safe_rect.size.y * 0.5)
	_room = Rect2(_safe_rect.position + Vector2(0.0, top), _safe_rect.size - Vector2(0.0, top))


## A resize: the metrics again, and the card the HUD theme in base px when no HUD root has given it
## one.
func _apply_metrics() -> void:
	_measure()
	if theme == null or _own_theme:
		theme = HudTheme.scaled(load(THEME_PATH), _dp)
		_own_theme = true
	_fit.apply_metrics(_dp)
	_tab.apply_metrics(_dp)
	_dock_key = -1  # A resize or turn: the dock is stood again at the next look.
	_dirty = true


func _on_next() -> void:
	if director != null:
		director.next()


func _on_skip() -> void:
	if director != null:
		director.skip()


func _on_beat_done(_done: TutorialBeatDef) -> void:
	if director != null and director.running():
		_show_gap()
	else:
		hide_mark()


func _on_lesson_over(_id: StringName) -> void:
	hide_mark()


func _unbind() -> void:
	if director.beat_shown.is_connected(show_beat):
		director.beat_shown.disconnect(show_beat)
		director.target_changed.disconnect(_on_target_changed)
		director.beat_done.disconnect(_on_beat_done)
		director.lesson_done.disconnect(_on_lesson_over)
		director.lesson_skipped.disconnect(_on_lesson_over)
