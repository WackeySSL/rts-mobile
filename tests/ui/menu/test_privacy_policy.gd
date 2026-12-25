extends GdUnitTestSuite
## The privacy policy inside the game (row 285): the packed copy equals the page we publish, the
## few Markdown marks become blocks, and every word of the page is on the screen's pages.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const PUBLISHED: String = "res://docs/store/privacy-policy.md"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")

var _window_size_before: Vector2i


func before_test() -> void:
	_window_size_before = get_window().size


func after_test() -> void:
	UiScale.clear_override()
	get_window().size = _window_size_before


func test_the_packed_copy_is_the_published_page() -> void:
	(
		assert_str(FileAccess.get_file_as_string(PrivacyPolicy.PATH))
		. override_failure_message("copy docs/store/privacy-policy.md to " + PrivacyPolicy.PATH)
		. is_equal(FileAccess.get_file_as_string(PUBLISHED))
	)
	assert_str(PrivacyPolicy.text()).is_not_equal(PrivacyPolicy.MISSING)


func test_the_marks_become_blocks() -> void:
	var blocks: Array[PagedText.Block] = (
		PrivacyPolicy
		. blocks(
			(
				"# Page\n\nFirst **line**\nand more.\n\n## One\nText:\n\n- a\n  long a\n- b\n\nAfter.\n\n"
				+ "Plain.\n\n- c\n\n## Two\n\nEnd."
			)
		)
	)
	var got: Array[Array] = []
	for block: PagedText.Block in blocks:
		got.append([block.title, block.body])
	(
		assert_array(got)
		. is_equal(
			[
				["", "First line and more."],
				["One", "Text:\n\u2022 a long a\n\u2022 b"],
				["", "After."],
				["", "Plain."],
				["", "\u2022 c"],
				["Two", "End."],
			]
		)
	)


## What Google Play asks a policy to say, and what our build must not claim yet.
func test_the_page_names_us_a_contact_and_what_google_collects() -> void:
	var text: String = PrivacyPolicy.text()
	for part: String in [
		"Privacy policy: Treadline",
		"AppCode ApS",
		"Questions about privacy",
		"IP address",
		"advertising ID",
		"How long data is kept",
		"Your rights",
	]:
		assert_str(text).contains(part)
	assert_str(text).not_contains("Remove ads")  # Not sold yet: it comes back with the purchase.


func test_every_word_is_on_the_pages_and_no_text_covers_another() -> void:
	for key: StringName in UiProfiles.smallest_phone():
		var profile: UiMetrics = UiProfiles.smallest_phone()[key]
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await await_idle_frame()
		var menu: Control = auto_free((load(MENU_SCENE) as PackedScene).instantiate())
		add_child(menu)
		var screen: PrivacyPolicyScreen = PrivacyPolicyScreen.new()
		(menu.get_node("MenuStack") as MenuStack).push(screen)
		await _frames(4)
		var read: String = ""
		for page: int in screen.paged.pages():
			var bottom: float = 0.0
			var shown: Array[Label] = []
			for child: Node in screen.paged.get_children():
				if (child as Label).visible:
					shown.append(child as Label)
			shown.sort_custom(func(a: Label, b: Label) -> bool: return a.position.y < b.position.y)
			for label: Label in shown:
				var said: String = "%s page %d: %s" % [key, page + 1, label.text.left(30)]
				assert_float(label.position.y).override_failure_message(said).is_greater_equal(
					bottom - 1.0
				)
				bottom = label.position.y + label.size.y
			for label: Label in screen.paged.body_labels():
				read += label.text + " "
			screen.pager_next.pressed.emit()
			await _frames(3)
		for block: PagedText.Block in PrivacyPolicy.blocks(PrivacyPolicy.text()):
			assert_str(_plain(read)).override_failure_message(str(key)).contains(_plain(block.body))
		menu.free()


## The text without its spaces and line breaks (a page cut may drop or add one).
func _plain(text: String) -> String:
	return text.replace("\n", "").replace("\t", "").replace(" ", "")


func _frames(count: int) -> void:
	for _i: int in count:
		await await_idle_frame()
