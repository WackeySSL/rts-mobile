class_name GuideSettingsDef
extends Resource
## Every number of the tutorial guide (ADR 0048 section 7): the instance is
## res://data/tutorial/guide_settings.tres, where all tuning happens. The colours are in the
## theme's `GuideTokens`. A test that wants another value calls `duplicate()` first.

## The card.
@export var card_max_width_dp: float = 0.0
@export var card_wide_dp: float = 0.0
@export var card_max_height_pct: int = 0
## On a short screen (a safe height under `card_short_below_dp`) the card may be this tall instead,
## and its prompt may scroll there (P619b, Michael 2026-12-14; ADR 0048 note).
@export var card_max_height_short_pct: int = 0
@export var card_short_below_dp: float = 0.0
## The blinking frame: its opacity eases between `blink_low_alpha_pct` and 100 over a period.
@export var blink_period_ms: int = 0
@export var blink_low_alpha_pct: int = 0
## The gesture hint.
@export var hint_cycle_ms: int = 0
@export var hint_rest_ms: int = 0
@export var hint_idle_ms: int = 0
@export var hint_tap_ms: int = 0
@export var hint_drag_ms: int = 0
@export var hint_pinch_ms: int = 0
@export var hint_hold_extra_ms: int = 0
@export var hint_size_dp: float = 0.0
## The room round the hand for the see-through test, and the longest drag toward a tile that is
## off the screen.
@export var hint_margin_dp: float = 0.0
@export var hint_drag_max_dp: float = 0.0
## How long the camera eases to a beat's off-screen subject at the beat's start (0: it jumps).
@export var recentre_ms: int = 0


## The card's height cap in percent of a safe height of `safe_height_dp`.
func height_pct(safe_height_dp: float) -> int:
	if card_max_height_short_pct > 0 and safe_height_dp < card_short_below_dp:
		return card_max_height_short_pct
	return card_max_height_pct
