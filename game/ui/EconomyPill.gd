class_name EconomyPill
extends PanelContainer
## The economy pill (ADR 0025 section 3, plan P119): the menu button, the credits and the power bar
## in one 48 dp pill at the top left, sideways and upright alike. It replaces `StatusPill` and the
## status line of the build band and strip. It reads the published snapshot only (the local
## player's credits and power) and sends nothing to the sim.
## Credits and power are tap areas of at least 48 dp each; a tap asks `HudState` for the ECONOMY
## unfold, which shows the detail card `EconomyCard` under the pill, and the next touch closes it.
## The menu button (`menu_pressed`) opens the pause menu (P124). Numbers keep fixed
## digit slots (`DigitRow`). Low power (`power_used` above `power_made`) is a word, a shape and a
## colour: the pill's border and the bar turn danger red, the bolt becomes the warning triangle and
## the word "LOW POWER" takes the numbers' place in the bar where it fits.
## Flashes (plan P119b, view only, from the published snapshots): a fall in the credits shows a red
## chip "-N" under the credits and a rise a green "+N", for `economy_flash_ms` of frame time (a
## further change inside that time adds to the chip and starts the time again); after a fall the
## number counts down to the new value in that time, a rise shows at once. A new match starts
## without a flash.
## This node takes the pill's rect from `HudCorners.place` (the top left corner), on `_ready`, on
## every resize and when its content changes size.
## The pill is as wide as its content and asks the layout for the room the numbers (on low power the
## word) need in the bar: the bar takes what is left (P85c's fit), the layout gives what the safe
## rect and the scope's corner leave, and what does not fit drops (the numbers, then the word; the
## triangle and the red edge stay). That room is never part of the pill's minimum size: a Control
## does not shrink below it, so the layout's cap would no longer work.
## The clock and the unit count (P618, ADR 0049 answer 7 A) follow the power: the match time
## ("12:48", from the snapshot's tick, so a pause stops it) and the local player's units against the
## rules' cap ("42/75", mobile rows and squads aboard, as `ProductionSpawn.mobile_rows` counts),
## each a glyph and fixed digit slots that are written only when the reading changes (the clock once
## a second, the count when it moves; ADR 0049 section 9). They take no touch. They show only where
## the top row has room: the pill asks the layout for them, and when the rect it gets is narrower
## both go and it asks again without them, measured and never by orientation.

signal menu_pressed
signal low_power_started  ## The power turned low (not on every refresh while it stays low).
signal economy_pressed  ## The credits or the power was tapped; the pill asks for the card itself.

const ICON_ART: String = "res://assets/art/svg/icons/%s.svg"
const VARIATION: StringName = &"EconomyPill"
const LOW_VARIATION: StringName = &"EconomyPillLow"
const TOKENS: StringName = &"HudTokens"
const BAR_VARIATION: StringName = &"PowerBar"
const BAR_LOW_VARIATION: StringName = &"PowerBarLow"
const BAR_HELD_VARIATION: StringName = &"PowerBarNeutral"  ## Low power held back: no state colour.
const NUMBER_VARIATION: StringName = &"PowerNumber"
const NUMBER_LOW_VARIATION: StringName = &"PowerNumberLow"
const GLYPH_DP: float = 24.0
const MENU_ICON_DP: float = 28.0  ## The menu button's glyph (the button is 48 dp).
const BAR_DP: Vector2 = Vector2(24.0, 28.0)  ## The bar's least size; it takes the rest of the pill.
const TAP_DP: float = 48.0
const GAP_DP: float = 4.0
const TEXT_PAD_DP: float = 4.0  ## Each side of the numbers and the word in the bar (P605: was 2).
## The widest power reading the pill is sized for (P605b): "used/made" in the thousands form
## (`power_text`). Below 10k a figure shows as thousands with one decimal and a "k", from 10k as
## whole thousands, so a figure is at most 4 characters and the reading 9 ("9.9k/9.9k"). The real
## readings stay under it (the building cap times the most power one building gives is well under
## 10k); a figure of 10k and over is a guard that is never wider. The pill asks the layout for this
## width in every state, so it does not change width as the reading grows, and the numbers never
## drop at any profile.
const WIDEST_POWER: String = "9.9k/9.9k"
const THOUSAND: int = 1000  ## From here a power figure shows in thousands.
const TEN_THOUSAND: int = 10000  ## From here in whole thousands.
## The upright phone at its narrowest (P605b: 360 dp wide, `HudCorners` leaves the pill 272 dp). The
## widest reading needs 19 dp more in the bar there than the pill's parts leave it, taken in this
## order (the taps stay 48 dp, the credits keep their 5 digit slots, the pill's gap to the scope
## stays): 1. the divider goes (6 dp with its gap), the gaps between the parts of the line go
## (8 dp) and the gaps inside a tap area are 2 dp (4 dp); 2. the coin and the bolt are 22 dp
## instead of 24 (4 dp).
const TIGHT_WIDTH_DP: float = 380.0
const TIGHT_LINE_GAP_DP: float = 0.0
const TIGHT_TAP_GAP_DP: float = 2.0
const TIGHT_GLYPH_DP: float = 22.0
const TEXT_EDGE_DP: float = 2.0  ## The dark edge of the numbers on the bar.
const SLACK_DP: float = 1.0  ## What the containers' rounding to whole px may take of the bar.
## The credits' slot: 99 999. The rules set no ceiling (a snapshot holds an int32); a bigger bank
## widens the pill by a digit once.
const CREDITS_DIGITS: int = 5
const CHIP_VARIATION: StringName = &"PowerNumberLow"  ## Dark digits, for a chip on a colour.
const CHIP_LOSS_VARIATION: StringName = &"EconomyChipLoss"
const CHIP_GAIN_VARIATION: StringName = &"EconomyChipGain"
## The low-power pulse (plan P89): the pill's plate and edge and the warning triangle breathe
## between the pill type's `pulse_full` (white) and `pulse_dim` colours over PULSE_MS in
## PULSE_STEPS steps, so the tint is written only when the step changes. The word stays at full
## strength: it is dark on the red bar and would lose its contrast. View feel, not a rule: no data
## key.
const PULSE_MS: float = 1400.0
const PULSE_STEPS: int = 6
const CHIP_GAP_DP: float = 4.0  ## Between the pill and the chip under its credits.
const CLOCK_GLYPH: String = "glyph_time"
const COUNT_GLYPH: String = "glyph_all_army"
const CLOCK_SLOTS: int = 4  ## "mm:ss": a match of an hour or more widens the clock by a digit once.
const FIT_SLACK_DP: float = 0.5  ## What rounding may take of the room the readings asked for.

@export var runner: MatchRunner
@export var safe_area: SafeAreaMargin  ## Its gap is the safe rect's (ADR 0025 section 2).
@export var feed: HudStateFeed  ## Its `state` is asked for the card; none: the pill has no card.
## The detail card, a root of the HUD beside the pill (a control outside a container cannot take a
## touch from a child of one, so the card is not the pill's child). Hidden until the ECONOMY unfold.
@export var card: EconomyCard

## False hides the low-power look (a tutorial lesson shows it from the beat that teaches power).
## The numbers stay true; only the warning is held back.
var warn_low: bool = true:
	set(value):
		if value == warn_low:
			return
		warn_low = value
		if _shown.x >= 0:
			_show(_shown.y, _shown.z)
var _line: HBoxContainer = HBoxContainer.new()
var _menu: Button = Button.new()
var _divider: VSeparator = VSeparator.new()
var _credits_tap: TapArea = TapArea.new()
var _credits_glyph: TextureRect
var _credits: DigitRow = DigitRow.new()
var _power_tap: TapArea = TapArea.new()
var _power_glyph: TextureRect
var _bar: ProgressBar = ProgressBar.new()
var _numbers: DigitRow = DigitRow.new()
var _word: Label = Label.new()
var _low: bool = false
var _held: bool = false  ## Low power that `warn_low` holds back: the bar has no state colour.
var _pulse_ms: float = 0.0  ## Time on low power, wrapped at PULSE_MS.
var _pulse_step: int = 0  ## The step the power area shows: 0 is full, PULSE_STEPS the dimmest.
var _shown: Vector3i = Vector3i(-1, -1, -1)  ## Credits, power made and power used on screen.
var _seen: Vector2i = Vector2i(-1, -1)  ## Serial and tick of the snapshot last read.
var _ring: IncomeRing = IncomeRing.new()  ## The card's income, fed from every snapshot.
var _sync_queued: bool = false
var _pill_min: DpMinSize  ## The pill's least size: `PILL_DP`, its height alone with no base (B37).
var _defaults: InputSettings = InputSettings.new()  ## The flash time when there is no feed.
var _chip: PanelContainer = PanelContainer.new()  ## The flash: a coloured chip under the credits.
var _chip_text: DigitRow = DigitRow.new()
var _displayed: int = 0  ## The credits on screen: counting down after a fall, else the real ones.
var _count_from: int = 0
var _count_ms: float = 0.0  ## Frame time left of the count-down.
var _count_total: float = 1.0  ## Its whole time, as it was when it began.
var _written: int = 0  ## The number the credits row shows (it starts at "0").
var _chip_amount: int = 0  ## The change the chip shows, signed.
var _chip_ms: float = 0.0  ## Frame time left of the chip.
var _clock_area: HBoxContainer = HBoxContainer.new()  ## The clock's glyph and digits.
var _clock: DigitRow = DigitRow.new()
var _clock_glyph: TextureRect
var _count_area: HBoxContainer = HBoxContainer.new()  ## The unit count's glyph and digits.
var _count: DigitRow = DigitRow.new()
var _count_glyph: TextureRect
var _readings_fit: bool = true  ## The layout gave the clock and the count their room.
var _map_room_dp: float = 0.0  ## The room the open full map leaves the pill (0: none, P619a).
var _reading: Vector3i = Vector3i(-1, -1, -1)  ## Seconds, own units and the cap on screen.


## A part of the pill that takes a tap: a press and a release on it, by the same finger.
class TapArea:
	extends HBoxContainer

	signal tapped

	var _finger: int = -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_to_group(TouchInput.CANCEL_GROUP)

	## A modal covers the screen: a finger that went down here is spent (TouchInput.CANCEL_GROUP).
	func cancel_gestures() -> void:
		_finger = -1

	func _gui_input(event: InputEvent) -> void:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch == null:
			return
		if touch.pressed:
			_finger = touch.index
		elif touch.index == _finger:
			_finger = -1
			if not touch.canceled and Rect2(Vector2.ZERO, size).has_point(touch.position):
				tapped.emit()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # A touch on the pill is never a gesture on the map.
	theme_type_variation = VARIATION
	_pill_min = _min_dp(self, HudCorners.PILL_DP)
	_line.name = "Line"
	add_child(_line)
	_menu.name = "Menu"
	_menu.icon = load(ICON_ART % "glyph_menu")
	_menu.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.flat = true
	_menu.focus_mode = Control.FOCUS_NONE
	_menu.pressed.connect(menu_pressed.emit)
	_min_dp(_menu, Vector2(TAP_DP, TAP_DP))
	_line.add_child(_menu)
	_divider.name = "Divider"
	_line.add_child(_divider)
	set_menu_shown(true)
	_credits_glyph = _fill_area(_credits_tap, "CreditsTap", "CreditsGlyph", "glyph_credits")
	_credits.name = "Credits"
	_credits.variation = &"NumberLabel"
	_credits.slots = CREDITS_DIGITS
	_credits_tap.add_child(_credits)
	_power_glyph = _fill_area(_power_tap, "PowerTap", "PowerGlyph", "glyph_power")
	_power_tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_bar()
	_count_glyph = _fill_reading(_count_area, "UnitCount", COUNT_GLYPH, _count)
	_clock_glyph = _fill_reading(_clock_area, "MatchClock", CLOCK_GLYPH, _clock)
	_clock.slots = CLOCK_SLOTS
	_clock.set_text(clock_text(0))
	_count.set_text("0/0")
	_credits.set_text("0")
	_numbers.set_text("0/0")
	for tap: TapArea in [_credits_tap, _power_tap]:
		tap.tapped.connect(economy_pressed.emit)
	_build_overlays()
	if feed != null:
		economy_pressed.connect(feed.state.open.bind(HudState.Unfold.ECONOMY))
		feed.state.changed.connect(_on_unfold_changed)
		feed.base_changed.connect(_show_base)
	get_viewport().size_changed.connect(_apply_dp)
	minimum_size_changed.connect(place)
	_apply_dp()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		DetachedParts.free_unparented(
			[
				_bar,
				_chip,
				_chip_text,
				_clock,
				_clock_area,
				_count,
				_count_area,
				_credits,
				_credits_tap,
				_divider,
				_line,
				_menu,
				_numbers,
				_power_tap,
				_word
			]
		)
		return
	if what == NOTIFICATION_THEME_CHANGED and _power_glyph != null:
		_tint()
		_fit_bar_text()
		place.call_deferred()  # After the labels below have heard of the theme too.


## A frame moves the flashes on by its time, then reads the published snapshot when it is a new
## one (a tick, or a new match), so a flash that starts now has all its time left.
func _process(delta: float) -> void:
	_advance(delta * 1000.0)
	_pulse(delta * 1000.0)
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap != null and Vector2i(snap.match_serial, snap.tick) != _seen:
		refresh()


## Shows the local player's credits and power from the published snapshot.
func refresh() -> void:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap == null or runner.scenario == null:
		return
	var player: int = runner.scenario.local_player
	var quiet: bool = snap.match_serial != _seen.x  # The first read, or a new match.
	_seen = Vector2i(snap.match_serial, snap.tick)
	var numbers: Vector3i = Vector3i(
		_entry(snap.credits, player),
		_entry(snap.power_made, player),
		_entry(snap.power_used, player)
	)
	if quiet:
		_ring.reset()
		_end_flashes(numbers.x)
	elif numbers.x != _shown.x:
		_flash(numbers.x)
	_ring.feed(snap.tick, _entry(snap.stat_harvested, player))
	if numbers != _shown:
		_shown = numbers
		_show(numbers.y, numbers.z)
	_show_reading(snap, player)
	if card != null and card.visible:
		card.show_from(snap, player, _ring.per_minute())


## The menu button and its divider show or hide (shown from `_ready` on, P124).
func set_menu_shown(shown: bool) -> void:
	_menu.visible = shown
	_divider.visible = shown and not _is_tight() and _credits_tap.visible


## The credits and the power show or hide with the base (B37, `HudStateFeed.base_shown`): with no
## base the pill is the menu button alone, and the layout takes the room back.
func _show_base() -> void:
	_credits_tap.visible = feed.base_shown
	_power_tap.visible = feed.base_shown
	_clock_area.visible = feed.base_shown and _readings_fit
	_count_area.visible = feed.base_shown and _readings_fit
	_pill_min.min_dp = HudCorners.PILL_DP if feed.base_shown else Vector2(0.0, HudCorners.PILL_DP.y)
	set_menu_shown(_menu.visible)
	place()


## Whether the pill shows low power.
func is_low() -> bool:
	return _low


## Takes the rect `HudCorners.place` gives the pill: in the top left corner, as wide as it asks
## (its content and the room the bar's text needs, at least 200 dp, at most what the layout has),
## inside the safe rect, in both orientations.
func place() -> void:
	if not is_inside_tree():  # A deferred call that outlived the match's scene.
		return
	var dp: float = UiScale.base_px_per_dp()
	var shown: HudCorners.Shown = HudCorners.Shown.new()
	var readings_dp: float = _readings_dp()
	var base_dp: float = _wanted_dp() - (readings_dp if _clock_area.visible else 0.0)
	shown.pill_width = base_dp + readings_dp if _power_tap.visible else base_dp
	shown.menu_only = not _power_tap.visible
	shown.drawer = feed != null and feed.state.is_open(HudState.Unfold.DRAWER)
	shown.card = card != null and card.visible
	shown.pill_room = _map_room_dp
	if shown.card:
		shown.card_height = card.get_combined_minimum_size().y / dp
	var margin_dp: float = (
		SafeAreaMargin.DEFAULT_MARGIN_DP if safe_area == null else safe_area.margin_dp
	)
	var safe: Rect2 = SafeAreaMargin.rect_inside(get_viewport().get_visible_rect(), margin_dp)
	var rects: Dictionary[StringName, Rect2] = HudCorners.place(
		safe, HudLayout.is_portrait(), dp, false, shown
	)
	var fits: bool = (
		_power_tap.visible
		and rects[HudCorners.PILL].size.x >= (shown.pill_width - FIT_SLACK_DP) * dp
	)
	if not fits and shown.pill_width != base_dp:
		shown.pill_width = base_dp
		rects = HudCorners.place(safe, HudLayout.is_portrait(), dp, false, shown)
	_fit_readings(fits)
	position = rects[HudCorners.PILL].position
	size = rects[HudCorners.PILL].size
	if shown.card and rects.has(HudCorners.CARD):
		card.position = rects[HudCorners.CARD].position
		card.size = rects[HudCorners.CARD].size
	_update_chip()


## The open full map stands beside the pill in the top row and leaves it `room_dp` (dp from the
## safe rect's left; 0 when the map is folded or stands elsewhere): the pill narrows to it, its
## readings step out (the clock and the count, then the power numbers, as when the layout gives
## less room), and its corner and height stay; they come back when the map folds (P619a, Michael
## 2026-12-14). `RadarMap` tells it.
func give_way(room_dp: float) -> void:
	if is_equal_approx(room_dp, _map_room_dp):
		return
	_map_room_dp = room_dp
	place()


## The flash chip is the pill's child outside its container, hanging under the credits. It is a
## cue and takes no touch. The card is `card`, placed in `place`.
func _build_overlays() -> void:
	_chip.name = "Flash"
	_chip.theme_type_variation = CHIP_LOSS_VARIATION
	_chip.top_level = true
	_chip.visible = false
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_text.name = "FlashText"
	_chip_text.variation = CHIP_VARIATION
	_chip.add_child(_chip_text)
	add_child(_chip)
	if card != null:
		card.minimum_size_changed.connect(place)


## The card follows `HudState` at the end of the frame: `call_deferred` runs after the GUI has
## routed the press that closed it, so the card still takes that press (it is no tap on the map).
func _on_unfold_changed(_previous: HudState.Unfold) -> void:
	if not _sync_queued:
		_sync_queued = true
		_sync_card.call_deferred()


func _sync_card() -> void:
	_sync_queued = false
	var want: bool = feed != null and card != null and feed.state.is_open(HudState.Unfold.ECONOMY)
	if card == null or want == card.visible:
		place()  # The drawer opening or closing narrows or widens the pill's room.
		return
	card.visible = want
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if want and snap != null and runner.scenario != null:
		card.show_from(snap, runner.scenario.local_player, _ring.per_minute())
	_update_chip()
	place()


## The credits changed to `credits`: the chip adds the change to what it shows (or starts), the
## shown number counts down after a fall and shows a rise at once.
func _flash(credits: int) -> void:
	var total: float = float(_flash_ms())
	if total <= 0.0:
		_end_flashes(credits)
		return
	_chip_amount = (_chip_amount if _chip_ms > 0.0 else 0) + credits - _shown.x
	_chip_ms = total
	if credits >= _displayed:
		_displayed = credits
		_count_ms = 0.0
	else:
		_count_from = _displayed
		_count_ms = total
		_count_total = total
	_write_credits()
	_chip_text.set_text("%+d" % _chip_amount)
	_chip.theme_type_variation = CHIP_LOSS_VARIATION if _chip_amount < 0 else CHIP_GAIN_VARIATION
	_update_chip()


## No flash: the credits show as they are.
func _end_flashes(credits: int) -> void:
	_chip_ms = 0.0
	_count_ms = 0.0
	_displayed = credits
	_write_credits()
	_update_chip()


## `ms` of frame time passed: the count-down and the chip run on, and end after `economy_flash_ms`.
func _advance(ms: float) -> void:
	if _count_ms > 0.0:
		_count_ms = maxf(_count_ms - ms, 0.0)
		var left: float = _count_ms / _count_total
		_displayed = _shown.x + roundi((_count_from - _shown.x) * left)
		_write_credits()
	if _chip_ms > 0.0:
		_chip_ms -= ms
		if _chip_ms <= 0.0:
			_update_chip()


## `ms` passed: on low power the pill's own drawing (its whole plate and edge) and the triangle
## follow a triangle wave in PULSE_STEPS steps (`self_modulate`, so the word and the numbers stay
## full), written only when the step changes; off low power both are full again and the wave
## starts over.
func _pulse(ms: float) -> void:
	var step: int = 0
	if _low:
		_pulse_ms = fmod(_pulse_ms + ms, PULSE_MS)
		step = clampi(
			roundi((1.0 - absf(2.0 * _pulse_ms / PULSE_MS - 1.0)) * PULSE_STEPS), 0, PULSE_STEPS
		)
	else:
		_pulse_ms = 0.0
	if step != _pulse_step:
		_pulse_step = step
		var tint: Color = get_theme_color(&"pulse_full", VARIATION).lerp(
			get_theme_color(&"pulse_dim", VARIATION), float(step) / PULSE_STEPS
		)
		self_modulate = tint
		_power_glyph.self_modulate = tint


## The step of the pulse the pill shows now (0 full).
func pulse_step() -> int:
	return _pulse_step


func _flash_ms() -> int:
	return (_defaults if feed == null else feed.state.settings).economy_flash_ms


func _write_credits() -> void:
	if _displayed != _written:  # No string is made while the shown integer stays.
		_written = _displayed
		_credits.set_text(str(_displayed))


## The chip shows while its time runs and the card (which has the credits) does not, under the
## credits.
func _update_chip() -> void:
	_chip.visible = _chip_ms > 0.0 and _chip_amount != 0 and not (card != null and card.visible)
	if _chip.visible:
		_chip.reset_size()
		var below: float = global_position.y + size.y + UiScale.dp(CHIP_GAP_DP)
		_chip.position = Vector2(_credits_tap.global_position.x, below)


## The width the pill asks of the layout, in dp: its content (the bar at its least) and what the
## numbers, or on low power the word, still need beyond that bar. The bar takes all the room the
## pill is given, so this is the width at which the text fits.
func _wanted_dp() -> float:
	var content: float = _line.get_combined_minimum_size().x
	content += get_theme_stylebox(&"panel").get_minimum_size().x
	if not _power_tap.visible:  # No base (B37): no room for the numbers.
		return content / UiScale.base_px_per_dp()
	var text: Control = _word if _low else _numbers
	var needs: float = maxf(text.get_combined_minimum_size().x, _numbers.width_of(WIDEST_POWER))
	var more: float = needs + 2.0 * UiScale.dp(TEXT_PAD_DP)
	more += UiScale.dp(SLACK_DP) - UiScale.dp(BAR_DP.x)
	return (content + maxf(more, 0.0)) / UiScale.base_px_per_dp()


## The power reading of the pill, "used/made". Each figure stands alone: below 1000 it is the
## integer, below 10k thousands with one decimal and a "k" ("1.2k"; a ".0" drops: "2k"), from 10k
## whole thousands ("12k"). The pill never shows more headroom than there is: used rounds up and
## made rounds down to the shown precision. Integer math only.
static func power_text(used: int, made: int) -> String:
	return "%s/%s" % [_thousands(used, true), _thousands(made, false)]


@warning_ignore("integer_division")
static func _thousands(value: int, round_up: bool) -> String:
	if value < THOUSAND:
		return str(value)
	if value >= TEN_THOUSAND:
		return "%dk" % (_div(value, THOUSAND, round_up))
	var tenths: int = _div(value, THOUSAND / 10, round_up)  # Tenths of a thousand.
	if tenths % 10 == 0:
		return "%dk" % (tenths / 10)
	return "%d.%dk" % [tenths / 10, tenths % 10]


@warning_ignore("integer_division")
static func _div(value: int, by: int, round_up: bool) -> int:
	return (value + by - 1) / by if round_up else value / by


static func _entry(values: PackedInt32Array, player: int) -> int:
	return values[player] if player >= 0 and player < values.size() else 0


static func _min_dp(control: Control, size_dp: Vector2) -> DpMinSize:
	var min_size: DpMinSize = DpMinSize.new()
	min_size.min_dp = size_dp
	control.add_child(min_size)
	return min_size


## One tap area: its name, the glyph in front, at least 48 dp each way.
func _fill_area(tap: TapArea, area_name: String, glyph_name: String, icon: String) -> TextureRect:
	tap.name = area_name
	_min_dp(tap, Vector2(TAP_DP, TAP_DP))
	_line.add_child(tap)
	var glyph: TextureRect = _glyph(glyph_name, icon)
	tap.add_child(glyph)
	return glyph


## One reading (P618): `<reading_name>Area` holds `<reading_name>Glyph` and the digits `row`
## (`<reading_name>`, the credits' look; a name the HUD has once only: the command bar has a
## "Count"). It takes no touch, so it needs no 48 dp.
func _fill_reading(
	area: HBoxContainer, reading_name: String, icon: String, row: DigitRow
) -> TextureRect:
	area.name = reading_name + "Area"
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(area)
	var glyph: TextureRect = _glyph(reading_name + "Glyph", icon)
	area.add_child(glyph)
	row.name = reading_name
	row.variation = &"NumberLabel"
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	area.add_child(row)
	return glyph


func _glyph(glyph_name: String, icon: String) -> TextureRect:
	var glyph: TextureRect = TextureRect.new()
	glyph.name = glyph_name
	glyph.texture = load(ICON_ART % icon)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_min_dp(glyph, Vector2(GLYPH_DP, GLYPH_DP))
	return glyph


## The width the clock and the count add to the line, in dp, shown or not.
func _readings_dp() -> float:
	var gap: float = _line.get_theme_constant(&"separation")
	var px: float = 0.0
	for area: HBoxContainer in [_clock_area, _count_area]:
		px += area.get_combined_minimum_size().x + gap
	return px / UiScale.base_px_per_dp()


## The clock and the count show when the layout gave them their room (and the base shows). A change
## moves the line's minimum size, so `place` runs again and asks without (or with) them.
func _fit_readings(fits: bool) -> void:
	if fits == _readings_fit and _clock_area.visible == fits:
		return
	_readings_fit = fits
	_clock_area.visible = fits
	_count_area.visible = fits


## The clock and the count from the published snapshot, written only when they change.
@warning_ignore("integer_division")
func _show_reading(snap: MatchSnapshot, player: int) -> void:
	var reading: Vector3i = Vector3i(
		snap.tick / Sim.TICK_RATE, own_units(snap, player), snap.unit_cap
	)
	if reading == _reading:
		return
	if reading.x != _reading.x:
		_clock.set_text(clock_text(reading.x))
	if reading.z != _reading.z:
		_count.slots = 2 * str(reading.z).length()  # "n/cap" never wider than "cap/cap".
		_count.refit()
	if reading.y != _reading.y or reading.z != _reading.z:
		_count.set_text("%d/%d" % [reading.y, reading.z])
	_reading = reading


## The match time as the pause card shows it: minutes, then two digits of seconds ("12:48").
@warning_ignore("integer_division")
static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


## The units of `player` that count toward the rules' `unit_cap`: its rows that can move (type
## speed above 0, tankers among them) and its squads aboard a carrier, as the sim counts them
## (`ProductionSpawn.mobile_rows`). It runs on a new snapshot only (15 times a second at most).
static func own_units(snap: MatchSnapshot, player: int) -> int:
	var owners: PackedInt32Array = snap.owner
	var types: PackedInt32Array = snap.type_index
	var speeds: PackedInt32Array = snap.type_speed
	var count: int = 0
	for row: int in owners.size():
		if owners[row] == player and speeds[types[row]] > 0:
			count += 1
	# A squad boards only a carrier of its own player (`Carry`), so the carrier's owner is the squad's.
	var carriers: PackedInt32Array = snap.pass_carrier
	for at: int in mini(snap.pass_count, carriers.size()):
		var carrier: int = snap.index_of(carriers[at])
		if carrier >= 0 and owners[carrier] == player:
			count += 1
	return count


func _build_bar() -> void:
	_bar.name = "PowerBar"
	_bar.theme_type_variation = BAR_VARIATION
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.max_value = 1.0
	_bar.value = 0.0
	_min_dp(_bar, BAR_DP)
	_power_tap.add_child(_bar)
	_numbers.name = "PowerText"
	_numbers.variation = NUMBER_VARIATION
	_numbers.edge_dp = TEXT_EDGE_DP
	_word.name = "PowerWord"
	_word.text = "Low power"
	_word.uppercase = true
	_word.theme_type_variation = &"PillWord"
	_word.visible = false
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for overlay: Control in [_numbers, _word]:
		# The full width and the middle of the bar. A line taller than the bar grows up and down
		# alike, never down alone.
		overlay.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
		overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(overlay)
	# A theme change reaches a label after its parents: the fit follows the labels' own sizes too.
	_bar.resized.connect(_fit_bar_text)
	_word.minimum_size_changed.connect(_text_changed)
	_numbers.minimum_size_changed.connect(_text_changed)


## The power numbers of the pill (the credits are `_write_credits`'). The look changes only when
## the low state does.
func _show(made: int, used: int) -> void:
	var low: bool = used > made and warn_low
	var held: bool = used > made and not warn_low
	_bar.max_value = maxi(made, 1)
	_bar.value = _bar.max_value if low else used
	_numbers.set_text(power_text(used, made))
	if low != _low:
		_low = low
		if low:
			low_power_started.emit()
		theme_type_variation = LOW_VARIATION if low else VARIATION
		_bar.theme_type_variation = BAR_LOW_VARIATION if low else BAR_VARIATION
		_numbers.variation = NUMBER_LOW_VARIATION if low else NUMBER_VARIATION
		_power_glyph.texture = load(ICON_ART % ("glyph_low_power" if low else "glyph_power"))
		_tint()
		place()  # The text that needs the room is another one.
	if held != _held:
		_held = held
		_bar.theme_type_variation = (
			BAR_HELD_VARIATION if held else (BAR_LOW_VARIATION if low else BAR_VARIATION)
		)
	_fit_bar_text()


## The glyphs' tints come from the theme's HUD tokens: money for the coin and the bolt, danger for
## the triangle.
func _tint() -> void:
	_credits_glyph.modulate = get_theme_color(&"money", TOKENS)
	_power_glyph.modulate = get_theme_color(&"danger" if _low else &"money", TOKENS)
	for glyph: TextureRect in [_clock_glyph, _count_glyph]:
		glyph.modulate = get_theme_color(&"text_dim", TOKENS)


## The text of the bar changed its size (a number, the theme): the pill asks again, and the text
## shows where it fits.
func _text_changed() -> void:
	place()
	_fit_bar_text()


## The word shows in the bar on low power where it fits, else the numbers where they fit; where
## neither fits the bar, the triangle and the colours speak alone.
func _fit_bar_text() -> void:
	var room: float = _bar.size.x - 2.0 * UiScale.dp(TEXT_PAD_DP)
	_word.visible = _low and _word.get_combined_minimum_size().x <= room
	_numbers.visible = not _word.visible and _numbers.get_combined_minimum_size().x <= room


## Whether the screen is the upright phone at its narrowest (`TIGHT_WIDTH_DP`).
func _is_tight() -> bool:
	if not HudLayout.is_portrait():
		return false
	return get_viewport().get_visible_rect().size.x / UiScale.base_px_per_dp() < TIGHT_WIDTH_DP


## Sizes are dp, so they follow a resize.
func _apply_dp() -> void:
	var tight: bool = _is_tight()
	_line.add_theme_constant_override(
		"separation", roundi(UiScale.dp(TIGHT_LINE_GAP_DP if tight else GAP_DP))
	)
	for tap: HBoxContainer in [_credits_tap, _power_tap, _clock_area, _count_area]:
		tap.add_theme_constant_override(
			"separation", roundi(UiScale.dp(TIGHT_TAP_GAP_DP if tight else GAP_DP))
		)
	var glyph_dp: float = TIGHT_GLYPH_DP if tight else GLYPH_DP
	for glyph: TextureRect in [_credits_glyph, _power_glyph, _clock_glyph, _count_glyph]:
		(glyph.get_child(0) as DpMinSize).min_dp = Vector2(glyph_dp, glyph_dp)
	_divider.visible = _menu.visible and not _is_tight()
	_menu.add_theme_constant_override("icon_max_width", roundi(UiScale.dp(MENU_ICON_DP)))
	_tint()
	_fit_bar_text()
	place()
	place.call_deferred()  # The labels' sizes follow the theme a moment later.
