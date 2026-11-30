class_name FrameCap
extends RefCounted
## The frame cap per screen (review row PERF1a, Michael, 2026-11-30): `Engine.max_fps` 60 while a
## match scene is the current scene and 30 on the main menu, to save the battery and the heat a
## phone of 90 or 120 Hz spends drawing frames nobody needs. The match draws at 60, the tick rate's
## interpolation target (the sim runs at 15 Hz whatever the cap); the menus move little and look
## the same at 30. The pause menu and the result screen are overlays of the match scene, so they
## keep 60. Any other scene (the boot intro, a dev scene without a runner) keeps the cap it found.
## MenuFlow applies it on every scene change (`SceneTree.scene_changed`) and once at its start; it
## is set nowhere else, and never from game/sim. Pure static helpers; the caps are view settings,
## not balance numbers.

const MATCH_FPS: int = 60
const MENU_FPS: int = 30
## A scene that changes nothing: the cap stays as it was.
const KEEP: int = -1
const MENU_SCENE: String = "res://scenes/menu/main_menu.tscn"
## A match scene is one with a MatchRunner child under this name (scenes/main.tscn, the perf arena).
const RUNNER_NODE: NodePath = ^"MatchRunner"


## The cap for `scene`: MATCH_FPS for a match, MENU_FPS for the main menu, KEEP for anything else
## (and for no scene).
static func fps_for(scene: Node) -> int:
	if scene == null:
		return KEEP
	if scene.get_node_or_null(RUNNER_NODE) is MatchRunner:
		return MATCH_FPS
	if scene.scene_file_path == MENU_SCENE:
		return MENU_FPS
	return KEEP


## Sets `Engine.max_fps` for `scene` (see `fps_for`); returns the cap now in force.
static func apply(scene: Node) -> int:
	var fps: int = fps_for(scene)
	if fps != KEEP:
		Engine.max_fps = fps
	return Engine.max_fps
