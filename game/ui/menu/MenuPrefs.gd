class_name MenuPrefs
extends RefCounted
## The player's Settings-screen values on the device (plan P526, ADR 0042 section 1): section
## `settings` of `SaveService`'s one save file, keys `sound_step`, `music_step`, `voice_step`
## (ADR 0057), `commander_step` and `commander_voice` (its Amendment 1), `reduced` and
## `match_music_off` (plan row M4). Vibration is `HudPrefs`' (section
## `hud`). Static functions only. A missing key, or one of another type, means the default.
## `MenuFlow` reads `reduced_effects()` into the boot scene's `IntroPlayer`, every `MenuStack`
## and, at each match start, `LifeSettings`; the volume steps and the music choice go through
## `apply_audio` once `AudioService` is up.

const SECTION: StringName = &"settings"
const KEY_SOUND: String = "sound_step"
const KEY_MUSIC: String = "music_step"
const KEY_VOICE: String = "voice_step"  ## The Voices slider: the unit voice lines (ADR 0057).
## The Commander slider and the "Commander voice" switch (ADR 0057 Amendment 1).
const KEY_COMMANDER: String = "commander_step"
const KEY_COMMANDER_VOICE: String = "commander_voice"
const KEY_REDUCED: String = "reduced"
const KEY_TIP: String = "deploy_tip"  ## The loading card's next tip (P668).
## The in-match tracks switched OFF (plan row M4): an Array of id Strings.
const KEY_MUSIC_OFF: String = "match_music_off"


## The saved step, or `fallback` when none is saved (or it is not an int).
static func sound_step(fallback: int) -> int:
	return _step(KEY_SOUND, fallback)


static func music_step(fallback: int) -> int:
	return _step(KEY_MUSIC, fallback)


static func voice_step(fallback: int) -> int:
	return _step(KEY_VOICE, fallback)


static func set_sound_step(step: int) -> Error:
	return _write(KEY_SOUND, step)


static func set_music_step(step: int) -> Error:
	return _write(KEY_MUSIC, step)


static func set_voice_step(step: int) -> Error:
	return _write(KEY_VOICE, step)


static func commander_step(fallback: int) -> int:
	return _step(KEY_COMMANDER, fallback)


static func set_commander_step(step: int) -> Error:
	return _write(KEY_COMMANDER, step)


## Whether the commander speaks (on until the player switches it off).
static func commander_voice() -> bool:
	var value: Variant = SaveService.get_section(SECTION).get(KEY_COMMANDER_VOICE, true)
	return value if value is bool else true


static func set_commander_voice(on: bool) -> Error:
	return _write(KEY_COMMANDER_VOICE, on)


## The in-match tracks switched OFF; empty (every track ON) when none is saved. Entries that are
## not Strings are dropped.
static func match_music_off() -> Array[StringName]:
	var out: Array[StringName] = []
	var value: Variant = SaveService.get_section(SECTION).get(KEY_MUSIC_OFF)
	if value is Array:
		for id: Variant in value:
			if id is String and not out.has(StringName(id)):
				out.append(StringName(id))
	return out


static func set_match_music_off(ids: Array[StringName]) -> Error:
	var strings: Array[String] = []
	for id: StringName in ids:
		strings.append(String(id))
	return _write(KEY_MUSIC_OFF, strings)


## Reduced effects, default off.
static func reduced_effects() -> bool:
	var value: Variant = SaveService.get_section(SECTION).get(KEY_REDUCED, false)
	return value is bool and value


static func set_reduced_effects(on: bool) -> Error:
	return _write(KEY_REDUCED, on)


## The index of the tip to show now, in 0 to count - 1, and moves the saved counter on by one (so
## the order is 0, 1, ..., count - 1, 0, ...; a save that cannot be written repeats the tip).
static func take_tip(count: int) -> int:
	var size: int = maxi(count, 1)
	var index: int = posmod(_step(KEY_TIP, 0), size)
	_write(KEY_TIP, posmod(index + 1, size))
	return index


## Puts the saved steps on `audio` (the `AudioService`); a step never saved stays as it is. The
## in-match OFF list always goes (every track ON when none is saved).
static func apply_audio(audio: Node) -> void:
	var values: Dictionary = SaveService.get_section(SECTION)
	if values.get(KEY_SOUND) is int:
		audio.call("set_sound_step", values[KEY_SOUND])
	if values.get(KEY_MUSIC) is int:
		audio.call("set_step", &"Music", values[KEY_MUSIC])
	if values.get(KEY_VOICE) is int:
		audio.call("set_voice_step", values[KEY_VOICE])
	if values.get(KEY_COMMANDER) is int:
		audio.call("set_step", &"Commander", values[KEY_COMMANDER])
	if values.get(KEY_COMMANDER_VOICE) is bool:
		audio.set("commander_enabled", values[KEY_COMMANDER_VOICE])
	var music: MatchMusic = audio.get("match_music") as MatchMusic
	if music != null:
		music.set_off(match_music_off())


static func _step(key: String, fallback: int) -> int:
	var value: Variant = SaveService.get_section(SECTION).get(key)
	return value if value is int else fallback


## Merges one key into the section. ERR_LOCKED on a newer save, ERR_INVALID_DATA on a refusal.
static func _write(key: String, value: Variant) -> Error:
	if SaveService.is_read_only():
		return ERR_LOCKED
	var values: Dictionary = SaveService.get_section(SECTION)
	values[key] = value
	return OK if SaveService.set_section(SECTION, values) else ERR_INVALID_DATA
