extends Node
## Developer tool (plan row P698): PNG shots of the deploy card and the pause card of a skirmish on
## a generated map, for Michael's look gate. Not part of the game.
##   xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --resolution WxH --path . \
##     res://tools/capture/match_cards_capture.tscn -- --out=<dir> --tag=<name> --what=deploy|pause
## Writes `<name>_<what>.png`: River Valley, size 64, map seed 31 (the longest landscape name).

const TEMPLATE: String = "res://data/scenarios/skirmish_heron_fords.tres"
const DUMMY: String = "res://data/ai/dummy_renew.tres"
const SETTLE_FRAMES: int = 30

var _out: String = ""
var _tag: String = ""
var _what: String = "pause"


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--what="):
			_what = arg.trim_prefix("--what=")
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("match_cards_capture: pass --out=<dir> after -- to save the shots")
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var spec: MapSpec = MapGen.spec_for(31, &"map_2", 64)
	if _what == "deploy":
		var card: DeployCard = DeployCard.new()
		add_child(card)
		card.attach(MenuFlow)
		var setup: MatchSetup = MatchSetup.new()
		setup.scenario_path = TEMPLATE
		setup.map_id = &"map_2"
		setup.map_spec = spec
		MenuFlow.match_loading.emit(setup)
	else:
		var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
		runner.scenario = load(TEMPLATE) as ScenarioDef
		runner.map_spec = spec
		var opponents: Array[AiDef] = [load(DUMMY) as AiDef]
		runner.opponents = opponents
		runner.tick_mode = MatchRunner.TickMode.SYNC
		add_child(main)
		await _settle()
		main.get_node("Hud/EconomyPill").menu_pressed.emit()
	await _settle()
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s_%s.png" % [_out, _tag, _what]
	image.save_png(path)
	print("match_cards_capture: wrote ", path)
	get_tree().quit()


func _settle() -> void:
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
