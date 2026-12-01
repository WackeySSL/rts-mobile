class_name ArtIntro
extends RefCounted
## The boot splash facts every platform shares (ADR 0058 section 2, plan rows SP2b and SP3): the
## key-art PNG of `scripts/gen-splash.sh`, the colour behind it and the engine's Cover stretch.
## project.godot, the Android system splash (`splash_screen/background_color` of every Android
## preset) and the web shell's loading picture (`html/head_include`) follow them; tests pin each.
## P520's icon-layer intro (the layer SVGs, the icon lockup PNG and their generator) retired in SP3.

## The deepest ink of the palette: behind the picture, the Android 12 system splash and the web
## page.
const SPLASH_BG: String = "#06080C"
## Godot 4.7.2's `application/boot_splash/stretch_mode` is the enum
## "Disabled,Keep,Keep Width,Keep Height,Cover,Ignore" (the property's own hint). Cover fills the
## window and crops the square's sides or top and bottom; IntroPlayer lays the picture out the same.
const BOOT_SPLASH_STRETCH_COVER: int = 4
const KEYART_SPLASH_PATH: String = "res://assets/art/splash/boot_splash_keyart.png"
const BOOT_SPLASH_SETTINGS: Dictionary[String, Variant] = {
	"application/boot_splash/image": KEYART_SPLASH_PATH,
	"application/boot_splash/show_image": true,
	"application/boot_splash/stretch_mode": BOOT_SPLASH_STRETCH_COVER,
	"application/boot_splash/bg_color": SPLASH_BG,
	"application/boot_splash/use_filter": true,
}
## The Android export option for the system splash's background (Android 12 and later). Godot
## writes it into the generated splash theme of a Gradle build; a prebuilt-template APK keeps the
## template's own (the phone check of row SP3).
const ANDROID_SPLASH_COLOR_KEY: String = "splash_screen/background_color"
## The web shell (Godot 4.7.2's default) shows the boot splash with `object-fit: contain`, that is
## Keep. This head include makes it Cover, so the loading picture is the intro's first frame, and
## turns the browser's own progress bar (bottom 10 %, over the picture's bar and wordmark) into a
## 4 px bar along the bottom edge, filling orange to cyan like the intro's bar
## (`IntroSettings.bar_from_color`, `bar_to_color`).
const WEB_SPLASH_COVER_CSS: String = (
	"<style>#status-splash.fullsize--true { object-fit: cover; }"
	+ " #status-progress { bottom: 0; width: 100%; height: 4px; margin: 0; border: 0;"
	+ " -webkit-appearance: none; appearance: none; background: rgba(240, 237, 232, 0.15); }"
	+ " #status-progress::-webkit-progress-bar { background: rgba(240, 237, 232, 0.15); }"
	+ " #status-progress::-webkit-progress-value {"
	+ " background: linear-gradient(90deg, #e88434, #40c4de); }"
	+ " #status-progress::-moz-progress-bar {"
	+ " background: linear-gradient(90deg, #e88434, #40c4de); }"
	+ "</style>"
)
