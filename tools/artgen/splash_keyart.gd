extends Node
## The key-art boot splash (plan row SP2a, ADR 0058 section 2): composes the dawn key art, a shade,
## the title, the AppCode ApS wordmark (the brand SVG, unmodified, only scaled) and the empty bar
## track into one square PNG at `IntroSettings.keyart_splash_path`. IntroPlayer v2 (SP2b) shows the
## same PNG with the same rects, so the engine's boot splash and the intro's first frame are one
## picture. It renders with the Compatibility renderer, so it needs a display:
##   bash scripts/gen-splash.sh            (xvfb-run, writes the PNG)
## Every number comes from `data/intro_settings.tres`; nothing here is tuned by hand.

const SETTINGS_PATH: String = "res://data/intro_settings.tres"
const FONT_PATH: String = "res://assets/art/fonts/roboto-condensed/RobotoCondensed-Bold.ttf"
const WORDMARK_PATH: String = "res://assets/art/brand/appcode_wordmark_white.svg"
const OUT_ARG: String = "--out="
const SETTLE_FRAMES: int = 4
## The shade's soft edge above and below the band it covers (PNG px).
const SHADE_FEATHER_PX: int = 90

var _out: String = ""
var _viewport: SubViewport
var _frames: int = 0


func _ready() -> void:
	var settings: IntroSettings = load(SETTINGS_PATH) as IntroSettings
	_out = settings.keyart_splash_path
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
	if DisplayServer.get_name() == "headless":
		# The scene scan instantiates every scene headless; nothing can be drawn there.
		print("splash_keyart: needs a display (run scripts/gen-splash.sh)")
		set_process(false)
		return
	_viewport = compose(settings)
	add_child(_viewport)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var image: Image = _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var path: String = ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	var error: Error = image.save_png(path)
	print("splash_keyart: %s (%d)" % [_out, error])
	set_process(false)
	get_tree().quit(0 if error == OK else 1)


## The square picture as a viewport: the key art filling it, a shade behind the title and behind
## the bar and wordmark, the title, the wordmark and the empty bar track.
static func compose(settings: IntroSettings) -> SubViewport:
	var side: int = settings.keyart_side
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(side, side)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var art: TextureRect = TextureRect.new()
	art.texture = load(settings.keyart_source) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.size = Vector2(side, side)
	viewport.add_child(art)
	var title: Rect2i = settings.title_rect
	var foot_top: int = mini(settings.bar_label_rect.position.y, settings.bar_rect.position.y)
	var foot_end: int = settings.keyart_wordmark_rect.end.y
	_shade(viewport, settings, side, title.position.y, title.end.y)
	_shade(viewport, settings, side, foot_top, foot_end)
	var label: Label = Label.new()
	label.text = settings.title_text
	label.add_theme_font_override("font", load(FONT_PATH) as Font)
	label.add_theme_font_size_override("font_size", settings.title_px)
	label.add_theme_color_override("font_color", Color(0.94, 0.93, 0.91))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(title.position)
	label.size = Vector2(title.size)
	viewport.add_child(label)
	var mark: TextureRect = TextureRect.new()
	mark.texture = load(WORDMARK_PATH) as Texture2D
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.position = Vector2(settings.keyart_wordmark_rect.position)
	mark.size = Vector2(settings.keyart_wordmark_rect.size)
	viewport.add_child(mark)
	var track: ColorRect = ColorRect.new()
	track.color = settings.bar_track_color
	track.position = Vector2(settings.bar_rect.position)
	track.size = Vector2(settings.bar_rect.size)
	viewport.add_child(track)
	return viewport


## A full-width band from `top` to `bottom` in the shade colour, fading out over the feather.
static func _shade(
	viewport: SubViewport, settings: IntroSettings, side: int, top: int, bottom: int
) -> void:
	var gradient: Gradient = Gradient.new()
	var clear: Color = Color(settings.shade_color, 0.0)
	var height: float = float(bottom - top + 2 * SHADE_FEATHER_PX)
	var edge: float = float(SHADE_FEATHER_PX) / height
	gradient.offsets = PackedFloat32Array([0.0, edge, 1.0 - edge, 1.0])
	gradient.colors = PackedColorArray([clear, settings.shade_color, settings.shade_color, clear])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
	var band: TextureRect = TextureRect.new()
	band.texture = texture
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.position = Vector2(0.0, float(top - SHADE_FEATHER_PX))
	band.size = Vector2(float(side), height)
	viewport.add_child(band)
