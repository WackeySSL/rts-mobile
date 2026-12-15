extends GdUnitTestSuite
## The card scene of the store videos (plan row V3, ADR 0058 section 6): every card kind in the
## wide and tall frames stands in the content column (the title-safe area, at most the frame's
## short side wide, so a square cut from a wide frame keeps it), the parts of the end card never
## overlap, the brand wordmark is the unmodified file, the emblems take their side's colour from
## the theme, the words are the game's own (MainMenuText), and a script checks its video cards.
## Headless: the layout is read from the built Controls, nothing is drawn (the stills are the
## look's proof, docs/proof/v3-cards/ on the shots branch).

const PREVIEW: String = "res://tools/capture/cards/cards_preview.tres"
const WORDMARK_PATH: String = "res://assets/art/brand/appcode_wordmark_white.svg"
const TOLERANCE_PX: float = 1.0
const CAPTION: String = (
	"Ironward came for the oil and the gas. Their old wells are running dry, and the deep fields"
	+ " are all they have left."
)

var _layer: CardLayer


func before_test() -> void:
	_layer = auto_free(CardLayer.new())


func test_the_content_column_is_title_safe_and_square_safe() -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		var column: Rect2 = CardLayer.content_rect(size)
		var short: float = minf(size.x, size.y)
		var safe: Rect2 = Rect2(Vector2.ZERO, size).grow(-short * CardLayer.SAFE_SHARE)
		(
			assert_bool(safe.grow(TOLERANCE_PX).encloses(column))
			. override_failure_message(str(size))
			. is_true()
		)
		# The middle square of the frame (what a square cut keeps) holds the whole column.
		var square: Rect2 = Rect2(
			Vector2((size.x - short) * 0.5, (size.y - short) * 0.5), Vector2(short, short)
		)
		assert_float(column.position.x).is_greater_equal(square.position.x - TOLERANCE_PX)
		assert_float(column.end.x).is_less_equal(square.end.x + TOLERANCE_PX)
		assert_float(column.get_center().x).is_equal_approx(size.x * 0.5, TOLERANCE_PX)


func test_every_card_stands_in_the_column_in_both_shapes() -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		var column: Rect2 = CardLayer.content_rect(size).grow(TOLERANCE_PX)
		for kind: StringName in VideoCard.KINDS:
			var card: Control = auto_free(_layer.build(_card(kind), size))
			var parts: Array[Control] = _parts(card)
			assert_bool(parts.is_empty()).override_failure_message(String(kind)).is_false()
			for part: Control in parts:
				var rect: Rect2 = Rect2(part.position, part.size)
				var label: String = "%s %s %s: %s in %s" % [size, kind, part.name, rect, column]
				if part is ColorRect:
					continue  # The backdrop and the scrims may reach the frame's edge.
				assert_bool(column.encloses(rect)).override_failure_message(label).is_true()
				if part is Label:  # One line fits, or the label is tall enough for its lines.
					assert_float(rect.size.y).override_failure_message(label).is_greater(0.0)


func test_the_end_cards_parts_never_overlap() -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		var card: Control = auto_free(_layer.build(_card(VideoCard.END), size))
		var names: Array[StringName] = [
			&"Emblem0", &"Side0", &"Emblem1", &"Side1", &"Title", &"Tagline", &"Wordmark"
		]
		var rects: Array[Rect2] = []
		for node_name: StringName in names:
			var part: Control = card.get_node(NodePath(String(node_name))) as Control
			assert_object(part).override_failure_message(String(node_name)).is_not_null()
			rects.append(Rect2(part.position, part.size))
		for a: int in rects.size():
			for b: int in range(a + 1, rects.size()):
				var label: String = (
					"%s: %s %s and %s %s" % [size, names[a], rects[a], names[b], rects[b]]
				)
				(
					assert_bool(rects[a].grow(-TOLERANCE_PX).intersects(rects[b]))
					. override_failure_message(label)
					. is_false()
				)
		# Ironward left of Facet, the title under both, the wordmark at the foot.
		assert_float(rects[0].get_center().x).is_less(rects[2].get_center().x)
		assert_float(rects[4].position.y).is_greater_equal(rects[1].end.y)
		assert_float(rects[6].position.y).is_greater_equal(rects[5].end.y)


func test_the_brand_is_unmodified_and_the_emblems_take_their_sides_colour() -> void:
	var theme: Theme = load(CardLayer.THEME_PATH) as Theme
	for kind: StringName in [VideoCard.WORDMARK, VideoCard.END]:
		var card: Control = auto_free(_layer.build(_card(kind), Vector2(1920, 1080)))
		var mark: TextureRect = card.get_node("Wordmark") as TextureRect
		assert_str(mark.texture.resource_path).is_equal(WORDMARK_PATH)
		assert_object(mark.modulate).is_equal(Color.WHITE)
		assert_object(mark.self_modulate).is_equal(Color.WHITE)
		assert_object(mark.material).is_null()
		# Scaled only: the frame keeps the file's own aspect.
		var aspect: float = float(mark.texture.get_width()) / mark.texture.get_height()
		assert_float(mark.size.x / mark.size.y).is_equal_approx(aspect, 0.01)
		var back: ColorRect = card.get_node("Backdrop") as ColorRect
		assert_object(back.color).is_equal(CardLayer.BACKDROP)
	var end: Control = auto_free(_layer.build(_card(VideoCard.END), Vector2(1080, 1920)))
	for side: int in range(2):
		var want: Color = theme.get_color(&"font_color", CardLayer.SIDE_LOOKS[side])
		assert_object((end.get_node("Emblem%d" % side) as TextureRect).modulate).is_equal(want)
		var name_label: Label = end.get_node("Side%d" % side) as Label
		assert_object(name_label.get_theme_color(&"font_color")).is_equal(want)
	assert_str((end.get_node("Side0") as Label).text).is_equal("IRONWARD")
	assert_str((end.get_node("Side1") as Label).text).is_equal("FACET")


func test_the_words_are_the_games_own_and_a_caption_shows_its_text() -> void:
	var size: Vector2 = Vector2(1080, 1920)
	var title: Control = auto_free(_layer.build(_card(VideoCard.TITLE), size))
	assert_str((title.get_node("Title") as Label).text).is_equal(
		MainMenuText.ENGLISH[MainMenuText.TITLE]
	)
	var tagline: Control = auto_free(_layer.build(_card(VideoCard.TAGLINE), size))
	assert_str((tagline.get_node("Tagline") as Label).text).is_equal(
		MainMenuText.ENGLISH[MainMenuText.TAGLINE]
	)
	assert_object(tagline.get_node("TaglineScrim")).is_not_null()
	var caption: Control = auto_free(_layer.build(_card(VideoCard.CAPTION), size))
	var line: Label = caption.get_node("Caption") as Label
	assert_str(line.text).is_equal(CAPTION)
	# A long caption wraps and its label is as tall as its lines.
	assert_int(line.autowrap_mode).is_not_equal(TextServer.AUTOWRAP_OFF)
	var font: Font = line.get_theme_font(&"font")
	var px: int = line.get_theme_font_size(&"font_size")
	assert_float(line.size.y).is_greater_equal(font.get_height(px) * 2.0 - TOLERANCE_PX)
	var scrim: ColorRect = caption.get_node("CaptionScrim") as ColorRect
	(
		assert_bool(Rect2(scrim.position, scrim.size).encloses(Rect2(line.position, line.size)))
		. is_true()
	)


func test_the_title_shrinks_to_fit_a_narrow_column() -> void:
	var font: Font = CardLayer.FONT_TITLE
	var px: int = CardLayer.fit_px(font, "TREADLINE", 400.0, 300.0)
	assert_int(px).is_less(400)
	(
		assert_float(font.get_string_size("TREADLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		. is_less_equal(300.0)
	)
	assert_int(CardLayer.fit_px(font, "TREADLINE", 40.0, 3000.0)).is_equal(40)


func test_show_at_draws_the_due_cards_and_rebuilds_only_on_a_change() -> void:
	var cards: Array[Resource] = [_card(VideoCard.WORDMARK, 0, 15), _card(VideoCard.TITLE, 15, 60)]
	var size: Vector2 = Vector2(1920, 1080)
	_layer.show_at(cards, 3, size)
	assert_int(_layer.get_child_count()).is_equal(1)
	var first: Node = _layer.get_child(0)
	assert_str(String(first.name)).is_equal("Card_wordmark")
	_layer.show_at(cards, 10, size)
	assert_object(_layer.get_child(0)).is_same(first)  # Same cards: nothing rebuilt.
	_layer.show_at(cards, 15, size)
	assert_str(String(_layer.get_child(0).name)).is_equal("Card_title")
	_layer.show_at(cards, 60, size)
	assert_int(_layer.get_child_count()).is_equal(0)


func test_a_card_and_a_script_report_their_problems() -> void:
	assert_array(_card(VideoCard.TITLE, 0, 15).problems(100)).is_empty()
	var bad_kind: VideoCard = _card(&"banner", 0, 15)
	assert_str(" ".join(bad_kind.problems(100))).contains("banner")
	assert_str(" ".join(_card(VideoCard.TITLE, 20, 20).problems(100))).contains("no ticks")
	assert_str(" ".join(_card(VideoCard.TITLE, 90, 200).problems(100))).contains("no ticks")
	var empty: VideoCard = _card(VideoCard.CAPTION, 0, 15)
	empty.text = "  "
	assert_str(" ".join(empty.problems(100))).contains("no text")
	var loaded: Dictionary = DemoScript.load_script(PREVIEW)
	assert_array(loaded["problems"] as PackedStringArray).is_empty()
	var demo: DemoScript = (loaded["demo"] as DemoScript).duplicate()
	demo.video_cards = [empty, null]
	var found: String = " ".join(demo.problems())
	assert_str(found).contains("no text")
	assert_str(found).contains("not a VideoCard")


func test_the_preview_shows_every_kind_at_its_stills() -> void:
	var demo: DemoScript = DemoScript.load_script(PREVIEW)["demo"] as DemoScript
	var seen: Array[StringName] = []
	for tick: int in demo.stills:
		for entry: Resource in demo.video_cards:
			var card: VideoCard = entry as VideoCard
			if card.shows_at(tick) and not seen.has(card.kind):
				seen.append(card.kind)
	for kind: StringName in VideoCard.KINDS:
		assert_bool(seen.has(kind)).override_failure_message(String(kind)).is_true()


func test_a_caption_with_line_breaks_takes_one_line_per_break_and_stays_in_its_scrim() -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		var card: VideoCard = _card(VideoCard.CAPTION)
		card.text = "Line one.\nLine two.\nLine three."
		var built: Control = auto_free(_layer.build(card, size))
		var line: Label = built.get_node("Caption") as Label
		var font: Font = line.get_theme_font(&"font")
		var px: int = line.get_theme_font_size(&"font_size")
		var spacing: int = line.get_theme_constant(&"line_spacing")
		var want: float = font.get_height(px) * 3.0 + spacing * 2.0
		assert_float(line.size.y).override_failure_message(str(size)).is_greater_equal(want - 0.5)
		var column: Rect2 = CardLayer.content_rect(size).grow(TOLERANCE_PX)
		var rect: Rect2 = Rect2(line.position, line.size)
		(
			assert_bool(column.encloses(rect))
			. override_failure_message("%s %s" % [size, rect])
			. is_true()
		)
		var scrim: ColorRect = built.get_node("CaptionScrim") as ColorRect
		assert_bool(Rect2(scrim.position, scrim.size).encloses(rect)).is_true()


func test_in_the_tree_every_label_is_as_tall_as_its_laid_out_lines() -> void:
	add_child(_layer)
	var tagline_caption: VideoCard = _card(VideoCard.CAPTION)
	tagline_caption.text = "Line one.\nLine two, a little longer than the first.\nLine three."
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		for card: VideoCard in [
			_card(VideoCard.TITLE),
			_card(VideoCard.TAGLINE),
			_card(VideoCard.CAPTION),
			tagline_caption,
			_card(VideoCard.END),
		]:
			var built: Control = _layer.build(card, size)
			_layer.add_child(built)
			await get_tree().process_frame
			for child: Node in built.get_children():
				var label: Label = child as Label
				if label == null:
					continue
				var why: String = "%s %s %s" % [size, card.kind, label.name]
				var real: Vector2 = label.get_combined_minimum_size()
				if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
					assert_float(real.x).override_failure_message(why).is_less_equal(
						label.size.x + TOLERANCE_PX
					)
				else:  # A wrapped label's minimum height is one line: ask it for its lines.
					var lines: int = label.get_line_count()
					var px: int = label.get_theme_font_size(&"font_size")
					var font: Font = label.get_theme_font(&"font")
					var spacing: int = label.get_theme_constant(&"line_spacing")
					real.y = font.get_height(px) * lines + spacing * (lines - 1)
				(
					assert_float(label.size.y)
					. override_failure_message("%s: %s, laid out %s" % [why, label.size, real])
					. is_greater_equal(real.y - TOLERANCE_PX)
				)
			_layer.remove_child(built)
			built.free()
	remove_child(_layer)


func test_the_tagline_and_a_caption_due_together_never_overlap() -> void:
	var demo: DemoScript = DemoScript.load_script(PREVIEW)["demo"] as DemoScript
	var together: Array[Resource] = []
	for entry: Resource in demo.video_cards:
		var card: VideoCard = entry as VideoCard
		if card.shows_at(150):
			together.append(card)
	assert_int(together.size()).is_equal(2)
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		var rects: Array[Rect2] = []
		for entry: Resource in together:
			var built: Control = auto_free(_layer.build(entry as VideoCard, size))
			for child: Node in built.get_children():
				if String(child.name).ends_with("Scrim"):
					rects.append(Rect2((child as Control).position, (child as Control).size))
		assert_int(rects.size()).is_equal(2)
		(
			assert_bool(rects[0].intersects(rects[1]))
			. override_failure_message("%s: %s and %s" % [size, rects[0], rects[1]])
			. is_false()
		)


func test_the_end_cards_group_stands_in_the_middle_of_the_column() -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		var card: Control = auto_free(_layer.build(_card(VideoCard.END), size))
		var top: float = (card.get_node("Emblem0") as Control).position.y
		var tag: Control = card.get_node("Tagline") as Control
		var middle: float = (top + tag.position.y + tag.size.y) * 0.5
		assert_float(middle).override_failure_message(str(size)).is_equal_approx(
			CardLayer.content_rect(size).get_center().y, 2.0
		)


func test_no_card_may_overlap_a_full_frame_card() -> void:
	var demo: DemoScript = (DemoScript.load_script(PREVIEW)["demo"] as DemoScript).duplicate()
	var end: VideoCard = _card(VideoCard.END, 180, 241)
	var caption: VideoCard = _card(VideoCard.CAPTION, 170, 200)
	var title: VideoCard = _card(VideoCard.TITLE, 0, 20)  # Over the wordmark's 0-15.
	var after: VideoCard = _card(VideoCard.TAGLINE, 15, 30)  # Starts as the wordmark ends: fine.
	demo.video_cards = [_card(VideoCard.WORDMARK, 0, 15), end, caption, title, after]
	var found: String = " ".join(demo.problems())
	assert_str(found).contains("the caption card at tick 170 overlaps the full-frame end card")
	assert_str(found).contains("the title card at tick 0 overlaps the full-frame wordmark card")
	assert_str(found).not_contains("tagline")


func _card(kind: StringName, from_tick: int = 0, to_tick: int = 15) -> VideoCard:
	var card: VideoCard = VideoCard.new()
	card.kind = kind
	card.from_tick = from_tick
	card.to_tick = to_tick
	card.text = CAPTION if kind == VideoCard.CAPTION else ""
	return card


func _parts(card: Control) -> Array[Control]:
	var parts: Array[Control] = []
	for child: Node in card.get_children():
		if child is Control:
			parts.append(child as Control)
	return parts
