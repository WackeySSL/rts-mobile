extends GdUnitTestSuite
## The test version's consent form (P404, finished in row 285): its words and buttons, a yes and a
## no of the same size and look, the privacy policy over it, Back, and that no word claims to be
## Google's. That it fits every phone is `test_menu_fits_one_screen.gd`.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")

var _window_size_before: Vector2i
var _answers: Array[String] = []


func before_test() -> void:
	_window_size_before = get_window().size
	PrefsRig.begin()
	MenuPrefs.set_reduced_effects(true)  # The policy cuts in: no slide to wait for.
	_answers = []


func after_test() -> void:
	UiScale.clear_override()
	get_window().size = _window_size_before
	PrefsRig.end()


func _open(with_close: bool, profile: UiMetrics = null) -> FakeConsentForm:
	var used: UiMetrics = profile if profile != null else UiProfiles.all()[&"desktop"]
	UiScale.set_override(used)
	get_window().size = used.window_size
	await await_idle_frame()
	var layer: FakeConsentForm = FakeConsentForm.build(
		with_close,
		func() -> void: _answers.append("yes"),
		func() -> void: _answers.append("no"),
		func() -> void: _answers.append("close")
	)
	auto_free(layer)
	add_child(layer)
	await _frames(4)
	return layer


func _frames(count: int) -> void:
	for _i: int in count:
		await await_idle_frame()


func _button(layer: FakeConsentForm, id: String) -> Button:
	return layer.find_child(id, true, false) as Button


func test_yes_and_no_have_the_same_size_look_and_side_on_every_profile() -> void:
	for profiles: Dictionary[StringName, UiMetrics] in [
		UiProfiles.all(), UiProfiles.portrait(), UiProfiles.smallest_phone()
	]:
		for key: StringName in profiles:
			var layer: FakeConsentForm = await _open(false, profiles[key])
			var yes: Button = _button(layer, "Accept")
			var no: Button = _button(layer, "Decline")
			var label: String = str(key)
			assert_vector(no.size).override_failure_message(label).is_equal(yes.size)
			assert_float(no.global_position.x).override_failure_message(label).is_equal(
				yes.global_position.x
			)
			assert_float(yes.size.y).override_failure_message(label).is_greater_equal(
				UiScale.dp(48.0) - 0.5
			)
			assert_str(no.theme_type_variation).is_equal(yes.theme_type_variation)
			assert_object(no.get_theme_color("font_color")).is_equal(
				yes.get_theme_color("font_color")
			)
			assert_int(no.get_theme_font_size("font_size")).is_equal(
				yes.get_theme_font_size("font_size")
			)
			assert_bool(yes.has_focus() or no.has_focus()).is_false()  # Neither is picked for you.
			layer.free()


func test_the_buttons_answer_and_close_stands_only_on_the_options_form() -> void:
	var first: FakeConsentForm = await _open(false)
	assert_object(_button(first, "Close")).is_null()
	assert_bool(first.is_in_group(FakeConsentForm.GROUP)).is_true()
	_button(first, "Accept").pressed.emit()
	_button(first, "Decline").pressed.emit()
	assert_array(_answers).is_equal(["yes", "no"])
	first.free()
	var options: FakeConsentForm = await _open(true)
	_button(options, "Close").pressed.emit()
	assert_array(_answers).is_equal(["yes", "no", "close"])


## Back needs an answer first: it closes the policy over the form, never the form itself, and
## never asks to quit.
func test_the_policy_opens_over_the_form_and_back_closes_only_the_policy() -> void:
	var layer: FakeConsentForm = await _open(false)
	var stack: MenuStack = layer.stack
	stack.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	assert_bool(stack.is_asking_to_quit()).is_false()
	assert_object(stack.current()).is_same(layer.form)
	_button(layer, "Policy").pressed.emit()
	await _frames(3)
	assert_object(stack.current()).is_instanceof(PrivacyPolicyScreen)
	assert_str(stack.current().back_link.text).is_equal(ConsentFormScreen.TITLE)
	stack.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	assert_object(stack.current()).is_same(layer.form)
	assert_array(_answers).is_empty()
	stack.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	assert_bool(stack.is_asking_to_quit()).is_false()


## The form says it is the test version's and that the store version shows Google's; no title or
## button names Google, so nobody takes it for Google's form.
func test_the_form_says_whose_it_is() -> void:
	var layer: FakeConsentForm = await _open(false)
	var words: String = ""
	for label: Node in layer.form.find_children("*", "Label", true, false):
		words += (label as Label).text + "\n"
	for part: String in ["Test version", "Google's own form", "Settings, Account, Privacy options"]:
		assert_str(words).contains(part)
	for text: String in [
		ConsentFormScreen.TITLE,
		ConsentFormScreen.AGREE,
		ConsentFormScreen.REFUSE,
		ConsentFormScreen.CLOSE
	]:
		assert_str(text.to_upper()).not_contains("GOOGLE")


func test_a_form_that_was_never_shown_leaves_nothing_behind() -> void:
	var noop: Callable = func() -> void: pass
	var layer: FakeConsentForm = FakeConsentForm.build(false, noop, noop, noop)
	var form: ConsentFormScreen = layer.form
	layer.free()
	assert_bool(is_instance_valid(form)).is_false()
