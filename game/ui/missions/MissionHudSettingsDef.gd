class_name MissionHudSettingsDef
extends Resource
## The objective card's numbers (ADR 0056 section 14, plan row P710a), in
## `data/missions/hud_settings.tres` (CLAUDE.md rule 5): how long the card stays open after it
## unfolds, and the dock's size caps (the tutorial card's: ADR 0048 section 1).

## Milliseconds the card stays unfolded after a start, a change or a message, then it folds.
@export var card_fold_ms: int = 6000
@export var card_max_width_dp: float = 560.0
@export_range(10, 90) var card_max_height_pct: int = 45
## Milliseconds of the unfold and fold slide; Reduced effects: none.
@export var card_slide_ms: int = 160
