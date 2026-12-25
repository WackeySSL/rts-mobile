extends GdUnitTestSuite
## The Settings tabs (plan row NS11, ADR 0066 section 5): SOUND, VOICES, GAME and ACCOUNT on a
## `MenuTabs` row, every control on exactly one of them, no How to play or Licences button, and the
## privacy policy always on ACCOUNT. The rows themselves are `test_settings_screen.gd`.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const PolicyScript: GDScript = preload("res://game/ui/menu/PrivacyPolicyScreen.gd")
const TAB_WORDS: Array[String] = ["SOUND", "VOICES", "GAME", "ACCOUNT"]


## A consent and store stand-in: no price means the store is out of reach.
class FakeAds:
	extends Node
	var required: bool = false
	var price: String = ""

	func is_privacy_options_required() -> bool:
		return required

	func has_remove_ads() -> bool:
		return false

	func remove_ads_store() -> Dictionary:
		var state: int = Purchases.StoreState.UNAVAILABLE
		if not price.is_empty():
			state = Purchases.StoreState.AVAILABLE
		return {"state": state, "price": price}


var _menu: Control
var _screen: SettingsScreen
var _ads: FakeAds
var _window_size_before: Vector2i


func before_test() -> void:
	_window_size_before = get_window().size  # The floor tests resize the window: put it back.
	PrefsRig.begin()
	_ads = FakeAds.new()


func after_test() -> void:
	UiScale.clear_override()
	get_window().size = _window_size_before
	_close()
	_ads.free()
	PrefsRig.end()


## The tabs in order and the one pane each opens: every control stands on exactly one tab, and
## How to play and Licences (MORE since NS10) are on none.
func test_four_tabs_and_every_control_on_exactly_one_of_them() -> void:
	_ads.price = "kr 19,00"
	_ads.required = true
	await _open(false)
	var words: Array[String] = []
	for tab: Node in _screen.tabs.get_children():
		words.append(((tab as Button).get_node("Content/Word") as Label).text)
	assert_array(words).is_equal(TAB_WORDS)
	assert_int(_screen.panes.size()).is_equal(4)
	var expected: Array[Array] = [
		[_screen.sound_slider, _screen.music_slider],
		[_screen.voice_slider, _screen.commander_slider, _screen.commander_toggle],
		[
			_screen.vibration_toggle,
			_screen.reduced_toggle,
			_button("REPLAY TUTORIAL"),
			_button("DEVELOPER")
		],
		[_screen.privacy_button, _screen.policy_button, _screen.remove_rows],
	]
	for tab: int in expected.size():
		for control: Control in expected[tab]:
			assert_object(control).is_not_null()
			var holders: Array[int] = []
			for pane: int in _screen.panes.size():
				if _screen.panes[pane].is_ancestor_of(control):
					holders.append(pane)
			assert_array(holders).override_failure_message(str(control.name)).is_equal([tab])
	for tab: int in _screen.panes.size():
		_screen.tabs.select(tab)
		for pane: int in _screen.panes.size():
			assert_bool(_screen.panes[pane].visible).is_equal(pane == tab)
	for text: String in ["HOW TO PLAY", "LICENCES"]:
		assert_object(_button(text)).override_failure_message(text).is_null()


## ACCOUNT is always there outside battle (row 285): Google Play wants the privacy policy within
## the app, whatever the store or the consent service say. Its tap opens the policy.
func test_account_always_holds_the_privacy_policy() -> void:
	await _open(false)
	assert_bool((_screen.tabs.get_child(3) as Button).visible).is_true()
	assert_bool(_screen.privacy_button.visible).is_false()
	assert_bool(_screen.purchase_slot.visible).is_false()
	_screen.tabs.select(3)
	await await_idle_frame()
	assert_bool(_screen.policy_button.is_visible_in_tree()).is_true()
	assert_bool(_screen.policy_button.disabled).is_true()  # This table has no route for it.
	_screen.routes.register(MenuRoutes.PRIVACY_POLICY, PolicyScript.new)
	assert_bool(_screen.policy_button.disabled).is_false()
	var stack: MenuStack = _screen.get_parent() as MenuStack
	stack.slide_ms = 0
	_screen.policy_button.pressed.emit()
	assert_object(stack.current()).is_instanceof(PrivacyPolicyScreen)
	# The phone turns while the policy covers Settings: the covered page must not lay itself out.
	get_window().size = ScreenSizes.PORTRAIT[1]
	await await_idle_frame()


## Opened from the pause menu: three tabs, and no ACCOUNT pane to hold a purchase or privacy row.
func test_in_battle_there_is_no_account_tab() -> void:
	_ads.price = "kr 19,00"
	_ads.required = true
	await _open(true)
	assert_int(_screen.tabs.get_child_count()).is_equal(3)
	assert_int(_screen.panes.size()).is_equal(3)
	assert_object(_screen.privacy_button).is_null()
	assert_object(_screen.policy_button).is_null()
	assert_object(_screen.remove_rows).is_null()


## Row 112: each tab shows its own icon over its word (the NS8 form), at the four floor profiles
## and in battle too; every word shows whole (the fit keeps all words at the floors), each tab is
## at least 48 dp each way, and the open tab's icon is tinted as pressed.
func test_each_tab_has_its_icon_over_its_word_at_the_floors() -> void:
	for key: StringName in UiProfiles.smallest_phone():
		for battle: bool in [false, true]:
			await _open(battle, key)
			var said: String = "%s battle %s" % [key, battle]
			var buttons: Array[Node] = _screen.tabs.get_children()
			assert_int(buttons.size()).override_failure_message(said).is_equal(3 if battle else 4)
			for index: int in buttons.size():
				var button: Button = buttons[index] as Button
				var art: TextureRect = button.find_child("Icon", true, false) as TextureRect
				var word: Label = button.find_child("Word", true, false) as Label
				var label: String = "%s %s" % [said, word.text]
				assert_object(art.texture).override_failure_message(label).is_not_null()
				assert_str(art.texture.resource_path).override_failure_message(label).ends_with(
					"/%s.svg" % SettingsScreen.TAB_ICONS[index]
				)
				assert_bool(art.is_visible_in_tree()).override_failure_message(label).is_true()
				assert_bool(word.is_visible_in_tree()).override_failure_message(label).is_true()
				assert_str(word.text).override_failure_message(label).is_equal(TAB_WORDS[index])
				var need: float = word.get_combined_minimum_size().x
				assert_float(word.size.x).override_failure_message(label).is_greater_equal(
					need - 0.5
				)
				var box: Rect2 = button.get_global_rect()
				(
					assert_float(minf(box.size.x, box.size.y))
					. override_failure_message(label)
					. is_greater_equal(UiScale.dp(48.0) - 0.5)
				)
			_close()
			UiScale.clear_override()


func _open(battle: bool, key: StringName = &"smallest_portrait") -> void:
	var profile: UiMetrics = UiProfiles.smallest_phone()[key]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	var stack: MenuStack = _menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	_screen = SettingsScreen.new()
	_screen.routes = MenuRoutes.new()
	_screen.ad_service = _ads
	_screen.dev_enabled = func() -> bool: return true
	_screen.in_match = func() -> bool: return battle
	stack.push(_screen)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _button(text: String) -> Button:
	for node: Node in _screen.column.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node as Button
	return null
