class_name IntroSettings
extends Resource
## Every number of the boot intro (ADR 0043 section 2, ADR 0058 section 2): view only, never loaded
## by `game/sim`. The instance is `res://data/intro_settings.tres`; the defaults here are the ones
## that file holds. P520's icon-layer fields retired with its art in plan row SP3.

## Timing (ms): the open-out starts when loading is done, `min_ms` has passed and the shown bar has
## been full for `bar_hold_ms` (P898; the bar takes at least `bar_min_fill_ms` to fill), or at a tap
## or Back once loading is done; after `max_ms` the drift and the flicker settle.
@export var min_ms: int = 600
@export var max_ms: int = 3000
@export var open_ms: int = 400
@export var fade_ms: int = 250
## Behind the picture (ArtIntro.SPLASH_BG, pinned by a test).
@export var background: Color = Color("#06080C")
## The menu the intro opens into and the extra loads it holds until then.
@export var menu_path: String = "res://scenes/menu/main_menu.tscn"
@export var load_paths: PackedStringArray = ["res://game/ui/theme.tres"]
## The UI theme, which must be one of `load_paths` (the intro waits only for those; a test pins it
## against `data/intro_settings.tres`): the percentage takes its face from its `bar_label_type`
## once it has loaded, as only the theme names a font (plan row P118).
@export var ui_theme_path: String = "res://game/ui/theme.tres"

## The key-art splash (plan rows SP2a and SP2b, ADR 0058 section 2): one square PNG, made by
## `scripts/gen-splash.sh` from the dawn key art, the title, the wordmark and the empty bar track.
## The engine shows it with its Cover stretch, and IntroPlayer shows it the same way. Every rect
## and point is in the PNG's own px, inside the centre square that every phone aspect keeps
## (`safe_ratio` of the side; a 21:9 phone keeps 43 %).
@export var keyart_source: String = "res://assets/art/backdrops/keyart_dawn.png"
@export var keyart_splash_path: String = "res://assets/art/splash/boot_splash_keyart.png"
@export var keyart_side: int = 1280
@export var safe_ratio: float = 0.42
@export var title_text: String = "TREADLINE"
@export var title_px: int = 84
@export var title_rect: Rect2i = Rect2i(380, 374, 520, 90)
@export var keyart_wordmark_rect: Rect2i = Rect2i(560, 862, 160, 21)
## The bar (P898, Michael 2026-12-14): 12 px tall (about 9 dp on a 1080x2400 phone), right above
## the wordmark, and its percentage in `bar_label_rect` above it. The label is drawn by IntroPlayer
## only: the boot PNG carries no number (the engine boot cannot move one).
@export var bar_rect: Rect2i = Rect2i(490, 816, 300, 12)
@export var bar_track_color: Color = Color(0.94, 0.93, 0.91, 0.35)
@export var bar_label_rect: Rect2i = Rect2i(490, 782, 300, 30)
@export var bar_label_px: int = 24
@export var bar_label_type: StringName = &"PillWord"  # Roboto Condensed Bold, 2 px tracking.
@export var bar_label_color: Color = Color(0.94, 0.93, 0.91, 0.95)
## The shown fill runs from 0 to 1 in no less than this (it never runs ahead of the real progress),
## and the full bar holds `bar_hold_ms` before the open-out, so a fast load still shows the bar
## filling. A tap or Back skips both.
@export var bar_min_fill_ms: int = 1200
@export var bar_hold_ms: int = 200
## No consent form opens within this time of the last tap, so a player tapping to skip the intro
## never answers it by accident (row 275).
@export var form_quiet_ms: int = 600
## The bar fills from Ironward orange to Facet cyan with the load's progress.
@export var bar_from_color: Color = Color8(232, 132, 52)
@export var bar_to_color: Color = Color8(64, 196, 222)
## The web build (row 248): before the engine's first frame the page itself shows the bar, its
## percentage and colours over the same baked track (the Web preset's `html/head_include`), with
## the download of the wasm and the pack as 0 to this share. The intro's bar goes on from there to
## 1, so it never runs back, and from its first frame it stands in for the page's. Off the web the
## intro's bar spans 0 to 1.
@export var web_shell_share: float = 0.9
## The baked shade behind the title and the bar, so they read on any part of the picture.
@export var shade_color: Color = Color(0.024, 0.031, 0.047, 0.55)
## The flare tips in the picture (PNG px) that flicker, the flicker's period and depth.
@export var flare_points: PackedVector2Array = PackedVector2Array(
	[Vector2(344.0, 474.0), Vector2(429.0, 474.0)]
)
@export var flare_period_ms: int = 170
@export var flare_depth: float = 0.35
## Each flare's glow: its size in PNG px and its colour (added over the picture).
@export var flare_glow_px: float = 40.0
@export var flare_color: Color = Color(1.0, 0.62, 0.28, 1.0)
## The open-out: the picture grows to this scale while the menu fades in over it.
@export var open_zoom: float = 1.04
## The drift: the picture slides this share of its width over `max_ms`.
@export var drift_ratio: float = 0.02
