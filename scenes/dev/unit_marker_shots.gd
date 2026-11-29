extends Node
## Developer tool: PNG shots of the unit selection-marker options in the real main scene, for
## Michael to pick one (2026-11-29). Not part of the game, and it changes no shipped marker: the
## options are drawn here by `MarkerPreview`, over the real rigs, with the real Ring hidden.
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 --path . \
##     res://scenes/dev/unit_marker_shots.tscn -- --out=<dir> [--portrait]
## The window is twice the base size (deviceScaleFactor 2): 2560 x 1440, or 1440 x 2560 with
## `--portrait`. Options: `ring` (today's, the before), `frame` (A, the buildings' brackets),
## `arcs` (B, a segmented ground ring) and `ticks` (C, L-ticks on a ground diamond).
## Each match is one faction (Ironward or Facet, own units), on a map of three ground bands (grass,
## sand, dark ore ground); each band holds a lone tank and a group of six mixed units. A shot is
## `<option>-<faction>-<ground>-z<zoom>[-portrait].png`. The sheets are made from the shots by
## `docs/proof/unit-marker/make_sheets.py`.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const RULES: String = "res://data/rules.tres"
const TERRAIN: String = "res://data/terrain/standard.tres"
const OUT_ARG: String = "--out="
const PORTRAIT_ARG: String = "--portrait"
const OPTIONS: Array[StringName] = [&"ring", &"frame", &"arcs", &"ticks"]
const ZOOMS: Array[float] = [1.0, 0.75]
## The ground bands: name, map symbol, the band's centre tile.
const BANDS: Array[Dictionary] = [
	{"name": "grass", "symbol": ".", "centre": Vector2i(15, 15)},
	{"name": "sand", "symbol": ":", "centre": Vector2i(45, 15)},
	{"name": "dark", "symbol": "o", "centre": Vector2i(75, 15)},
]
const BAND_W: int = 30
const MAP_SIZE: Vector2i = Vector2i(90, 30)
const FACTIONS: Array[Dictionary] = [
	{
		"name": "ironward",
		"faction": "res://data/factions/fossil.tres",
		"triad": 0,
		"tank": "heavy_tank",
		"group":
		["rifle_squad", "rocket_squad", "light_tank", "heavy_tank", "artillery", "harvester"],
	},
	{
		"name": "facet",
		"faction": "res://data/factions/renew.tres",
		"triad": 3,
		"tank": "renew_tank",
		"group":
		[
			"renew_rifle",
			"renew_rocket",
			"renew_scout",
			"renew_tank",
			"renew_artillery",
			"renew_tanker"
		],
	},
]
## The group's six places, tiles from the band centre: two rows of three, two tiles apart.
const GROUP_AT: Array[Vector2i] = [
	Vector2i(1, -1),
	Vector2i(3, -1),
	Vector2i(5, -1),
	Vector2i(1, 1),
	Vector2i(3, 1),
	Vector2i(5, 1)
]
const LONE_AT: Vector2i = Vector2i(-3, 0)
const MarkerPreview: GDScript = preload("res://scenes/dev/marker_preview.gd")
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 6

var _out: String = ""
var _portrait: bool = false
var _faction: int = 0
var _main: Node = null
var _preview: Node2D = null
var _shots: Array[Dictionary] = []
var _shot: int = 0
var _frames: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		_portrait = _portrait or arg == PORTRAIT_ARG
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("unit_marker_shots: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_start_match()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	if _shot >= _shots.size():
		_next_faction()
		return
	var spec: Dictionary = _shots[_shot]
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var zoom: float = spec["zoom"]
	camera.zoom = Vector2(zoom, zoom)
	var centre: Vector2i = spec["centre"]
	var look: Vector2 = IsoProjection.cell_centre_px(centre.x, centre.y)
	camera.centre_on(look + Vector2(0.0, -12.0))
	_preview.set("mode", spec["option"])
	if _frames < SETTLE_FRAMES + SHOT_FRAMES * (_shot + 1):
		return
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(_out.path_join(spec["file"]))
	print("unit_marker_shots: %s" % spec["file"])
	_shot += 1


func _next_faction() -> void:
	_faction += 1
	if _faction >= FACTIONS.size() or _portrait:
		get_tree().quit()
		return
	_main.queue_free()
	_main = null
	_start_match()


func _start_match() -> void:
	var side: Dictionary = FACTIONS[_faction]
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = _scenario(side)
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false
	var unit_layer: UnitLayer = _main.get_node("UnitLayer") as UnitLayer
	_preview = MarkerPreview.new()
	_preview.set("unit_layer", unit_layer)
	_main.add_child(_preview)
	_shots.clear()
	_shot = 0
	_frames = 0
	for band: Dictionary in BANDS:
		for zoom: float in ZOOMS:
			for option: StringName in OPTIONS:
				if _portrait and (band["name"] != "grass" or zoom != 1.0):
					continue
				var file: String = (
					"%s-%s-%s-z%s%s.png"
					% [option, side["name"], band["name"], zoom, "-portrait" if _portrait else ""]
				)
				_shots.append(
					{"option": option, "zoom": zoom, "centre": band["centre"], "file": file}
				)
	_select_all_own.call_deferred(runner, unit_layer)


func _select_all_own(runner: MatchRunner, unit_layer: UnitLayer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var snap: MatchSnapshot = runner.snapshot
	var ids: PackedInt32Array = PackedInt32Array()
	for row: int in snap.unit_id.size():
		if snap.owner[row] == 1:
			ids.append(snap.unit_id[row])
	unit_layer.set_selected(ids)
	# Today's ring per type, for the report: the drawn footprint and the ring's semi-axis at zoom 1.
	var dp: float = UiScale.base_px_per_dp()
	for row: int in snap.unit_id.size():
		var type: int = snap.type_index[row]
		var sheet: IsoSheetDef = unit_layer.world_sort.sheet(snap.type_ids[type])
		var semi: float = RingSize.semi_px(snap.type_selection_radius[type], sheet, dp)
		print(
			(
				"unit_marker_shots: ring %s footprint %.1f semi %.1f band %.1f px"
				% [snap.type_ids[type], RingSize.footprint_px(sheet), semi, semi * 20.0 / 72.0]
			)
		)


func _scenario(side: Dictionary) -> ScenarioDef:
	var map: MapDef = MapDef.new()
	map.terrain = load(TERRAIN)
	var rows: PackedStringArray = PackedStringArray()
	for y: int in MAP_SIZE.y:
		var row: String = ""
		for x: int in MAP_SIZE.x:
			row += BANDS[x / BAND_W]["symbol"]
		rows.append(row)
	map.rows = rows
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = MAP_SIZE
	scenario.map = map
	scenario.rules = load(RULES)
	scenario.player_count = 2
	var faction: FactionDef = load(side["faction"])
	scenario.factions = [null, faction, faction]
	scenario.team_triads = PackedInt32Array([0, side["triad"], 1])
	for band: Dictionary in BANDS:
		var centre: Vector2i = band["centre"]
		scenario.spawns.append(_spawn(1, side["tank"], centre + LONE_AT))
		for k: int in GROUP_AT.size():
			scenario.spawns.append(_spawn(1, side["group"][k], centre + GROUP_AT[k]))
	# The opponent: one squad in a far corner, out of every shot.
	scenario.spawns.append(_spawn(2, side["group"][0], Vector2i(MAP_SIZE.x - 1, MAP_SIZE.y - 1)))
	return scenario


func _spawn(owner: int, unit: String, tile: Vector2i) -> SpawnDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = owner
	spawn.unit = load("res://data/units/%s.tres" % unit)
	spawn.count = 1
	spawn.origin_tile = tile
	return spawn
