class_name MusicTrackDef
extends Resource
## One in-match music track of the picker (plan row M4): the id the deck and the prefs use, the
## title Settings shows, the stream's path, its tempo and its loop start. The loop runs from
## `loop_start_ms` to the end of the file (the file is trimmed to a bar end), as Godot loops an Ogg.
## View only: never loaded by `game/sim`.

@export var id: StringName = &""
@export var title: String = ""
@export_file("*.ogg", "*.mp3", "*.wav") var path: String = ""
@export var bpm: int = 0
@export var loop_start_ms: int = 0
