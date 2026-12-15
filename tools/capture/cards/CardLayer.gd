class_name CardLayer
extends CanvasLayer
## The card scene of the store and social videos (plan row V3, ADR 0058 section 6; the plan's
## "Title cards and brand"): it draws the `VideoCard`s due at a tick over the capture director's
## frame, in the frame's own size, so one layout serves the wide (16:9) and tall (9:16) shapes and
## the square cut from the middle of a wide frame. Every word and picture stands in the content
## column: the frame's title-safe area (a `SAFE_SHARE` margin on each side), at most a square of
## the frame's short side wide, centred, so a square crop of a wide frame keeps it whole.
## The brand files are unmodified: the white wordmark on the dark card, scaled only. The emblems
## are tinted with their side's name colour from the game's theme, as the game does. TREADLINE is
## Roboto Condensed and the tagline and captions Inter, the game's fonts. Tools only.

const WORDMARK_ART: Texture2D = preload("res://assets/art/brand/appcode_wordmark_white.svg")
const EMBLEMS: Array[Texture2D] = [
	preload("res://assets/art/svg/icons/emblem_fossil.svg"),
	preload("res://assets/art/svg/icons/emblem_renew.svg"),
]
const SIDE_NAMES: Array[StringName] = [MainMenuText.SIDE_FOSSIL, MainMenuText.SIDE_RENEW]
const SIDE_LOOKS: Array[StringName] = [&"SideNameFossil", &"SideNameRenew"]
const THEME_PATH: String = "res://game/ui/theme.tres"
const FONT_TITLE: Font = preload("res://assets/art/fonts/roboto-condensed/RobotoCondensed-Bold.ttf")
const FONT_LINE: Font = preload("res://assets/art/fonts/inter/Inter-Regular.ttf")
const FONT_CAPTION: Font = preload("res://assets/art/fonts/inter/Inter-Bold.ttf")
## The boot splash's colour, so the first second and the end card match the game's own dark.
const BACKDROP: Color = Color8(6, 8, 12)
const INK: Color = Color8(240, 238, 232)
const SCRIM: Color = Color(0.02, 0.03, 0.05, 0.62)
const OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.7)
const SAFE_SHARE: float = 0.05
## Sizes as shares of the content column's width.
const TITLE_PX: float = 0.16
const TAGLINE_PX: float = 0.05
const CAPTION_PX: float = 0.045
const SIDE_PX: float = 0.055
const EMBLEM_SHARE: float = 0.13
const WORDMARK_SHARE: float = 0.55  ## The opening card's wordmark.
const END_WORDMARK_SHARE: float = 0.3

var _shown: Array[VideoCard] = []
var _theme: Theme


func _init() -> void:
	layer = 60  # Over the director's lower thirds (50).
	_theme = load(THEME_PATH) as Theme


## The content column of a frame of `size`: the title-safe area, at most a square of the short
## side, centred.
static func content_rect(size: Vector2) -> Rect2:
	var short: float = minf(size.x, size.y)
	var safe: Rect2 = Rect2(Vector2.ZERO, size).grow(-short * SAFE_SHARE)
	var width: float = minf(safe.size.x, short * (1.0 - 2.0 * SAFE_SHARE))
	return Rect2(Vector2((size.x - width) * 0.5, safe.position.y), Vector2(width, safe.size.y))


## The largest font size up to `px` at which each of `text`'s lines (split at "\n") stands on one
## line of `width`.
static func fit_px(font: Font, text: String, px: float, width: float) -> int:
	var size: int = maxi(roundi(px), 1)
	while size > 8 and _widest(font, text, size) > width:
		size -= 1
	return size


## The width of the widest of `text`'s lines (split at "\n") at `size`.
static func _widest(font: Font, text: String, size: int) -> float:
	var widest: float = 0.0
	for paragraph: String in text.split("\n"):
		widest = maxf(
			widest, font.get_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		)
	return widest


## Draws the cards of `cards` due at `tick` in a frame of `size`, when they differ from the shown.
func show_at(cards: Array[Resource], tick: int, size: Vector2) -> void:
	var due: Array[VideoCard] = []
	for entry: Resource in cards:
		var card: VideoCard = entry as VideoCard
		if card != null and card.shows_at(tick):
			due.append(card)
	if due == _shown:
		return
	_shown = due
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for card: VideoCard in due:
		add_child(build(card, size))


## One card as a Control the size of the frame (the tests read its parts by name).
func build(card: VideoCard, size: Vector2) -> Control:
	var root: Control = Control.new()
	root.name = StringName("Card_" + String(card.kind))
	root.size = size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column: Rect2 = content_rect(size)
	var w: float = column.size.x
	match card.kind:
		VideoCard.WORDMARK:
			_backdrop(root, size)
			_picture(root, &"Wordmark", WORDMARK_ART, w * WORDMARK_SHARE, column.get_center())
		VideoCard.TITLE:
			var title: Label = _line(
				root,
				&"Title",
				MainMenuText.ENGLISH[MainMenuText.TITLE],
				FONT_TITLE,
				w * TITLE_PX,
				w
			)
			title.position = Vector2(column.position.x, size.y * 0.28 - title.size.y * 0.5)
		VideoCard.TAGLINE:
			var tag: Label = _line(
				root,
				&"Tagline",
				MainMenuText.ENGLISH[MainMenuText.TAGLINE],
				FONT_LINE,
				w * TAGLINE_PX,
				w
			)
			_band(root, tag, Vector2(column.position.x, size.y * 0.64), w)
		VideoCard.CAPTION:
			var line: Label = _line(root, &"Caption", card.text, FONT_CAPTION, w * CAPTION_PX, w)
			_band(root, line, Vector2(column.position.x, column.end.y - line.size.y * 1.2), w)
		VideoCard.END:
			_backdrop(root, size)
			_end(root, column)
	return root


func _end(root: Control, column: Rect2) -> void:
	var w: float = column.size.x
	var title: Label = _line(
		root, &"Title", MainMenuText.ENGLISH[MainMenuText.TITLE], FONT_TITLE, w * TITLE_PX, w
	)
	var tag: Label = _line(
		root, &"Tagline", MainMenuText.ENGLISH[MainMenuText.TAGLINE], FONT_LINE, w * TAGLINE_PX, w
	)
	var emblem: float = w * EMBLEM_SHARE
	var gap: float = w * 0.04
	var block: float = emblem + gap + w * SIDE_PX + title.size.y + gap * 0.5 + tag.size.y
	var y: float = column.get_center().y - block * 0.5
	# The sides: Ironward's emblem and name left of the middle, Facet's right, as the menu pairs them.
	for side: int in range(2):
		var colour: Color = _theme.get_color(&"font_color", SIDE_LOOKS[side])
		var dir: float = -1.0 if side == 0 else 1.0
		var x: float = column.get_center().x + dir * w * 0.25
		var art: TextureRect = _picture(
			root, StringName("Emblem%d" % side), EMBLEMS[side], emblem, Vector2(x, y + emblem * 0.5)
		)
		art.modulate = colour
		var side_name: Label = _line(
			root,
			StringName("Side%d" % side),
			MainMenuText.ENGLISH[SIDE_NAMES[side]],
			FONT_TITLE,
			w * SIDE_PX,
			w * 0.4
		)
		side_name.add_theme_color_override(&"font_color", colour)
		side_name.position = Vector2(x - side_name.size.x * 0.5, y + emblem + gap * 0.2)
	y += emblem + gap + w * SIDE_PX
	title.position = Vector2(column.position.x, y)
	tag.position = Vector2(column.position.x, title.position.y + title.size.y + gap * 0.5)
	var mark_w: float = w * END_WORDMARK_SHARE
	var mark_h: float = mark_w * WORDMARK_ART.get_height() / WORDMARK_ART.get_width()
	_picture(
		root,
		&"Wordmark",
		WORDMARK_ART,
		mark_w,
		Vector2(column.get_center().x, column.end.y - mark_h)
	)


func _backdrop(root: Control, size: Vector2) -> void:
	var back: ColorRect = ColorRect.new()
	back.name = &"Backdrop"
	back.color = BACKDROP
	back.size = size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(back)


## A picture `width` wide (its own aspect) centred on `centre`; unmodified art, scaled only.
func _picture(
	root: Control, node_name: StringName, art: Texture2D, width: float, centre: Vector2
) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = node_name
	rect.texture = art
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size = Vector2(width, width * art.get_height() / art.get_width())
	rect.position = centre - rect.size * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rect)
	return rect


## A centred label `width` wide: one line at up to `px`, or wrapped (a caption, the tagline) where
## even 70 % of `px` does not hold it on one line.
func _line(
	root: Control, node_name: StringName, text: String, font: Font, px: float, width: float
) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var size: int = fit_px(font, text, px, width)
	if size < roundi(px * 0.7):
		size = roundi(px)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", INK)
	label.add_theme_color_override(&"font_outline_color", OUTLINE)
	label.add_theme_constant_override(&"outline_size", maxi(roundi(size * 0.08), 2))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	# From the font, not the label's minimum size: the card is built outside the tree, where a
	# label has not laid its lines out yet. The wrap width is the label's, less nothing (no style).
	var wrap: bool = label.autowrap_mode != TextServer.AUTOWRAP_OFF
	var lines: int = line_count(font, text, size, width if wrap else INF)
	var spacing: int = label.get_theme_constant(&"line_spacing")
	var high: float = font.get_height(size) * lines + spacing * (lines - 1)
	label.size = Vector2(width, ceilf(high))
	return label


## The lines `text` takes at `size`: one per "\n" paragraph, each wrapped at word ends to `width`.
static func line_count(font: Font, text: String, size: int, width: float) -> int:
	var lines: int = 0
	for paragraph: String in text.split("\n"):
		lines += 1
		var line: String = ""
		for word: String in paragraph.split(" ", false):
			var trial: String = word if line.is_empty() else line + " " + word
			if (
				line.is_empty()
				or font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width
			):
				line = trial
			else:
				lines += 1
				line = word
	return lines


## Puts `label` at `at` on a scrim band of the column's width, a little taller than the label.
func _band(root: Control, label: Label, at: Vector2, width: float) -> void:
	var pad: float = label.get_theme_font_size(&"font_size") * 0.4
	var scrim: ColorRect = ColorRect.new()
	scrim.name = StringName(String(label.name) + "Scrim")
	scrim.color = SCRIM
	scrim.position = at - Vector2(0.0, pad)
	scrim.size = Vector2(width, label.size.y + 2.0 * pad)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)
	root.move_child(scrim, label.get_index())
	label.position = at
