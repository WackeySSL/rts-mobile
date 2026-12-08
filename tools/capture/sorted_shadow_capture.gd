extends Node
## Developer tool (plan row P687d): close shots of a lifted rig's shadow on a plateau of the
## Highland showcase, before and after P687d, for the look gate. One tank stands on a plateau
## cell; it is shot facing `d06` (a sorted direction) and `d07` (an in-between heading). "after"
## is what the game draws (the sorted copy, `IsoAtlas.SORTED_SHADOW`, the nearest of 8
## directions); "before" dresses the same sprite with the unsorted 16-direction shadow, as before
## P687d. Not part of the game.
##   xvfb-run -a -s "-screen 0 2000x2000x24" godot --rendering-driver opengl3 \
##     --resolution 1920x1080 --path . res://tools/capture/sorted_shadow_capture.tscn \
##     -- --out=<dir> [--zoom=2]
## Writes `shadow-<before|after>-d06-z<zoom>.png` and the same for `d07`, cropped round the tank.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_highland_showcase.tres"
const SETTLE_FRAMES: int = 20
const TANK: String = "res://data/units/light_tank.tres"
const CROP: Vector2i = Vector2i(480, 360)  ## Window px round the tank, at the chosen zoom.
const SHOTS: Array[Array] = [[6, "after"], [6, "before"], [7, "after"], [7, "before"], [6, "bg"]]

var _out: String = ""
var _zoom: float = 2.0
var _main: Node
var _frames: int = 0
var _row: int = -1
var _shot: int = 0
var _wait: int = 0
var _spawned: bool = false
var _bare: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--bare":
			_bare = true
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.trim_prefix("--zoom="))
	if _out.is_empty():
		print("sorted_shadow_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	(_main.get_node("MatchRunner") as MatchRunner).scenario = load(SCENARIO)
	(_main.get_node("UnitLayer") as UnitLayer).reveal_enemies = true
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false
	(_main.get_node("MatchRunner") as MatchRunner).paused = true


func _process(_delta: float) -> void:
	_frames += 1
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	var units: UnitLayer = _main.get_node("UnitLayer") as UnitLayer
	if _frames == 3:
		_place(runner.snapshot, units)
	if _frames < SETTLE_FRAMES or _row < 0:
		return
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(_zoom, _zoom)
	var rig: UnitLayer.Rig = units.rig(_row) as UnitLayer.Rig
	camera.centre_on(rig.position + rig.shift)
	if _wait == 0:
		_pose(units, rig, SHOTS[_shot][0], SHOTS[_shot][1] == "before")
		if _bare:  # Shadow only: the hull and turret hidden; "bg" hides the shadow too.
			for part: int in [UnitLayer.HULL, UnitLayer.TURRET]:
				if rig.sprites[part] != null:
					rig.sprites[part].visible = false
			rig.sprites[UnitLayer.SHADOW].visible = SHOTS[_shot][1] != "bg"
		_wait = 4
		return
	_wait -= 1
	if _wait > 0:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var size: Vector2i = image.get_size()
	var at: Vector2i = (size - CROP) / 2
	var name: String = (
		("bare-" if _bare else "")
		+ "shadow-%s-d%02d-z%d.png" % [SHOTS[_shot][1], SHOTS[_shot][0], roundi(_zoom)]
	)
	image.get_region(Rect2i(at, CROP)).save_png(_out.path_join(name))
	print("sorted_shadow_capture: %s (shadow page %s)" % [name, _page_of(rig)])
	_shot += 1
	if _shot >= SHOTS.size():
		get_tree().quit()


## A tank onto the cell nearest the map's centre whose 5 x 5 cells are all high, so it stands
## lifted: the showcase starts with no vehicle, so the match starts again with one spawned there.
func _place(snap: MatchSnapshot, units: UnitLayer) -> void:
	var field: ReliefField = (_main.get_node("WorldSort") as WorldSort).relief
	var best: Vector2i = Vector2i(-1, -1)
	var centre: Vector2 = Vector2(snap.map_cols, snap.map_rows) / 2.0
	for row: int in range(2, snap.map_rows - 2):
		for col: int in range(2, snap.map_cols - 2):
			if not _high_block(field, col, row):
				continue
			if (
				best.x < 0
				or Vector2(col, row).distance_to(centre) < Vector2(best).distance_to(centre)
			):
				best = Vector2i(col, row)
	for row: int in snap.unit_count():  # A tank first, else any 16-direction vehicle.
		var rig: UnitLayer.Rig = units.rig(row) as UnitLayer.Rig
		var sheet: IsoSheetDef = units._sheets[row] if row < units._sheets.size() else null
		if rig == null or sheet == null or sheet.counts[0] != 16:
			continue
		if _row < 0 or rig.sprites[UnitLayer.TURRET] != null:
			_row = row
		if rig.sprites[UnitLayer.TURRET] != null:
			break
	if best.x < 0:
		push_error("sorted_shadow_capture: no plateau")
		get_tree().quit(1)
		return
	if _row < 0 and not _spawned:  # The showcase starts with no vehicle: start again with a tank.
		_spawned = true
		var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
		var tank: SpawnDef = SpawnDef.new()
		tank.owner = 1
		tank.unit = load(TANK)
		tank.count = 1
		tank.origin_tile = best
		scenario.spawns = scenario.spawns.duplicate()
		scenario.spawns.append(tank)
		_main.queue_free()
		_main = (load(MAIN_SCENE) as PackedScene).instantiate()
		(_main.get_node("MatchRunner") as MatchRunner).scenario = scenario
		(_main.get_node("UnitLayer") as UnitLayer).reveal_enemies = true
		add_child(_main)
		(_main.get_node("FogLayer") as FogLayer).visible = false
		(_main.get_node("MatchRunner") as MatchRunner).paused = true
		_frames = 0
		return
	if _row < 0:
		push_error("sorted_shadow_capture: no vehicle")
		get_tree().quit(1)
		return
	snap.pos_x[_row] = best.x * 1000 + 500
	snap.pos_y[_row] = best.y * 1000 + 500
	snap.prev_pos_x[_row] = snap.pos_x[_row]
	snap.prev_pos_y[_row] = snap.pos_y[_row]
	print("sorted_shadow_capture: tank row %d on high cell %s" % [_row, best])


## Whether the 5 x 5 cells round (`col`, `row`) all stand at a lift.
func _high_block(field: ReliefField, col: int, row: int) -> bool:
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			if field.lift_at((col + dx) * 1000 + 500, (row + dy) * 1000 + 500) <= 0:
				return false
	return true


## Turns the rig to `d<dir>` (hull and turret) and, for "before", dresses its shadow with the
## unsorted 16-direction frame, as the game drew a lifted shadow before P687d.
func _pose(units: UnitLayer, rig: UnitLayer.Rig, dir: int, before: bool) -> void:
	var angle: float = (dir - UnitLayer.D_EAST) * TAU / 16.0
	units._heading[_row] = angle
	units._aim[_row] = angle
	units._turret[_row] = angle
	units._frames[_row * 2] = UnitLayer.NO_FRAME
	units._frames[_row * 2 + 1] = UnitLayer.NO_FRAME
	var owner_id: int = (_main.get_node("MatchRunner") as MatchRunner).snapshot.owner[_row]
	units._show_hull(_row, owner_id)
	units._show_turret(_row, owner_id)
	if before:
		var sort: WorldSort = units.world_sort
		var sheet: IsoSheetDef = units._sheets[_row]
		var shadow: Sprite2D = rig.sprites[UnitLayer.SHADOW]
		sort.dress(shadow, sheet, IsoAtlas.SHADOW)
		sort.show_frame(shadow, sheet, IsoAtlas.SHADOW, dir, owner_id)


func _page_of(rig: UnitLayer.Rig) -> String:
	var atlas: IsoAtlas = (_main.get_node("WorldSort") as WorldSort).atlas
	var texture: Texture2D = rig.sprites[UnitLayer.SHADOW].texture
	return "sorted" if texture == atlas.texture(IsoAtlas.PAGE_SORTED) else "unsorted"
