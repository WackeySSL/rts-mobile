extends Node2D
## Wires the main scene to its match: the camera clamps its centre into the map's diamond that
## MapView takes from the runner's World (the scene does not set the size), and starts on the
## centre of the played scenario's camera tile: a generated map's own start, not its template's.
## It also gives UiSounds, the unit lines and the commander the scenario's local player, and a
## lesson's match gets its coach (`TutorialHost`, P544).
## BattleSounds wires itself through its own runner export.

@export var runner: MatchRunner
@export var map_view: MapView
@export var camera: RtsCamera
@export var ui_sounds: UiSounds
## The unit voice lines (ADR 0057): it gets the local player, and UiSounds asks it before a click.
@export var unit_voices: UnitVoices
## The commander event lines (ADR 0057 Amendment 1): it gets the local player, and the unit lines
## give way to it (`UnitVoices.commander`).
@export var commander_voice: CommanderVoice

## The service that plays the music: the `AudioService` autoload unless a test sets another node
## with `play_music`.
var audio: Node = null


func _ready() -> void:
	var scenario: ScenarioDef = runner.scenario
	# A generated Skirmish plays a copy of the template whose camera tile is the local start
	# (GeneratedMatch.scenario_for); the template's tile is a corner of another map.
	var played: ScenarioDef = runner.played_scenario if runner.played_scenario != null else scenario
	camera.set_map_rect(map_view.map_diamond_px())
	camera.centre_on(
		IsoProjection.cell_centre_px(played.camera_start_tile.x, played.camera_start_tile.y)
	)
	ui_sounds.local_player = scenario.local_player
	if unit_voices != null:
		unit_voices.local_player = scenario.local_player
		ui_sounds.unit_voices = unit_voices
	if commander_voice != null:
		commander_voice.local_player = scenario.local_player
		if unit_voices != null:
			unit_voices.commander = commander_voice
	if runner.snapshot != null and runner.snapshot.tick > 0:
		_on_first_tick(runner.snapshot.tick)  # A restored match enters paused at its stored tick.
	else:
		runner.ticked.connect(_on_first_tick, CONNECT_ONE_SHOT)
	TutorialHost.attach(self)  # Only a lesson's match gets a director (P544).
	MissionHost.attach(self)  # Only a mission's match gets its objective card (P710a).


## The match music starts with the first published tick (ADR 0041 section 5), once.
func _on_first_tick(_tick: int) -> void:
	audio = audio if audio != null else get_node_or_null("/root/AudioService")
	var music: MatchMusic = audio.get(&"match_music") as MatchMusic if audio != null else null
	if music != null:
		music.start()  # The player's pick or the shuffle (plan row M4).
	elif audio != null:
		audio.call(&"play_music", &"battle")
