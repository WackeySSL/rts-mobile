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
## Keep. This head include makes it Cover, so the loading picture is the intro's first frame, hides
## the browser's own progress bar and styles the page's bar (`#tl-fill`) and percentage (`#tl-pct`),
## which the preset's script draws over the picture's baked track in the intro's place and colours
## (row 248; the script's numbers are pinned by `tests/view/intro/test_intro_web_shell.gd`).
const WEB_SPLASH_COVER_CSS: String = (
	"<style>#status-splash.fullsize--true { object-fit: cover; }"
	+ " #status-progress { opacity: 0; }"
	+ " #tl-fill, #tl-pct { position: fixed; display: none; margin: 0; padding: 0;"
	+ " pointer-events: none; z-index: 2; }"
	+ " #tl-pct { align-items: flex-end; justify-content: center; color: rgba(240, 237, 232, 0.95);"
	+ " font-family: 'Roboto Condensed', sans-serif-condensed, 'Arial Narrow', sans-serif;"
	+ " font-weight: 700; line-height: 1; white-space: nowrap; }"
	+ "</style>"
)
