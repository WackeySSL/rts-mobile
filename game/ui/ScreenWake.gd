class_name ScreenWake
extends RefCounted
## Keeps a phone browser's screen on while a perf run records (plan P692): the web build asks for a
## Screen Wake Lock (`navigator.wakeLock.request("screen")`) through JavaScriptBridge, because
## Godot's web display server does not implement `screen_set_keep_on` (the APK honours that, and the
## perf arena keeps calling it). A browser drops the lock when the tab is hidden, so while it is
## wanted a `visibilitychange` listener asks again when the tab shows. Off the web, without
## JavaScriptBridge or without the API it does nothing and fails silently.

## Asks for the lock (`on`) or releases it, in the page. The script keeps its state on `window`, so
## a second call with the same value is harmless.
const JS_ON: String = """
(function () {
	var w = window;
	w.__rtsWakeWanted = true;
	if (!('wakeLock' in navigator)) { return; }
	var get = function () {
		if (!w.__rtsWakeWanted || document.visibilityState !== 'visible' || w.__rtsWakeLock) {
			return;
		}
		navigator.wakeLock.request('screen').then(function (lock) {
			w.__rtsWakeLock = lock;
			lock.addEventListener('release', function () { w.__rtsWakeLock = null; });
		}).catch(function () {});
	};
	if (!w.__rtsWakeHooked) {
		w.__rtsWakeHooked = true;
		document.addEventListener('visibilitychange', get);
	}
	get();
})();
"""
const JS_OFF: String = """
(function () {
	var w = window;
	w.__rtsWakeWanted = false;
	if (w.__rtsWakeLock) {
		w.__rtsWakeLock.release().catch(function () {});
		w.__rtsWakeLock = null;
	}
})();
"""


## Asks for the screen to stay on (`on`) or lets it sleep again. A no-op off the web.
static func set_on(on: bool) -> void:
	if not available():
		return
	JavaScriptBridge.eval(JS_ON if on else JS_OFF)


## Whether this build can ask the browser: the web platform with JavaScriptBridge.
static func available() -> bool:
	return OS.has_feature("web") and ClassDB.class_exists(&"JavaScriptBridge")
