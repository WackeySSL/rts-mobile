extends SceneTree
## The bake scene entry (ADR 0053 section 5): renders one `_detail.tres` model to raw frames, one
## PNG per part and direction, at `--scale` texels per art px, with no post-processing. Run it
## through `bash scripts/prerender.sh`, which checks the pinned image first and starts it under
## xvfb on Forward+ over Vulkan.
##   --model res://.../<id>_detail.tres   --sheet res://.../<id>_sheet.tres   --out DIR
##   [--dirs all|6,7,..]  [--scale 8]  [--team #D234D2]  [--composite]  [--no-ssao]
## --composite also writes `<id>_both_dNN.png`: the hull with its turret or head seated at the
## sheet's mount, on the union of the two canvases. Exit 0 done, 1 a model or frame failed, 2 a
## wrong argument.

var _rig: BakeRig
var _opts: Dictionary = {"dirs": "all", "scale": "8", "team": ArtPalette.SENTINEL[1]}
## Set when a frame could not be saved: the run then writes no `bake_info.json` and exits 1.
var _save_failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _read_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in args.size():
		if args[i].begins_with("--"):
			var flag: bool = i + 1 >= args.size() or args[i + 1].begins_with("--")
			_opts[args[i].trim_prefix("--")] = "" if flag else args[i + 1]


func _run() -> void:
	_read_args()
	if not (_opts.has("model") and _opts.has("sheet") and _opts.has("out")):
		printerr("bake_model: --model, --sheet and --out are required")
		quit(2)
		return
	var model: DetailModel = DetailModel.read(_opts.model)
	var sheet: IsoSheetDef = load(_opts.sheet) as IsoSheetDef
	var problems: PackedStringArray = model.problems() if model != null else ["no model"]
	if sheet == null or not problems.is_empty():
		printerr("bake_model: ", ", ".join(problems))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_opts.out)
	_rig = BakeRig.new()
	root.add_child(_rig)
	if model.art_model != "":
		_rig.setup(
			not _opts.has("no-ssao"),
			BakeRig.BUILDING_SUN_ENERGY,
			BakeRig.BUILDING_LIGHT,
			BakeRig.BUILDING_LIGHT
		)
	else:
		_rig.setup(not _opts.has("no-ssao"))
	var made: int = await _bake(model, sheet)
	_rig.free()
	BakeMaterials.release()
	if _save_failed:
		printerr("bake_model: %s FAILED, a frame could not be saved" % model.art_id)
		quit(1)
		return
	_write_info()
	print("bake_model: renderer ", stamp())
	print("bake_model: %s, %d frames in %s" % [model.art_id, made, _opts.out])
	quit(0 if made > 0 else 1)


## The renderer line of the manifest stamp, "Vulkan 1.4.318 - Forward+ - llvmpipe".
static func stamp() -> String:
	var method: String = RenderingServer.get_current_rendering_method()
	var names: Dictionary = {"forward_plus": "Forward+", "mobile": "Mobile"}
	var device: String = RenderingServer.get_video_adapter_name().get_slice(" (", 0)
	return (
		"%s %s - %s - %s"
		% [
			"Vulkan",
			RenderingServer.get_video_adapter_api_version(),
			names.get(method, method),
			device
		]
	)


func _bake(model: DetailModel, sheet: IsoSheetDef) -> int:
	var materials: Dictionary = BakeMaterials.for_model(model, Color(_opts.team))
	var nodes: Dictionary = {}
	for part: StringName in _parts(model, sheet):
		var mesh: BakeMesh = BakeMesh.new(model.art_id)
		_build(model, part, mesh)
		nodes[part] = mesh.to_node(materials)
		if nodes[part] == null:
			push_error("bake_model refuses " + mesh.cap_error())
			return 0
		print("bake_model: %s %s %d triangles" % [model.art_id, part, mesh.triangles])
	var made: int = await _shadow(model, sheet)
	var seat: StringName = &"turret" if nodes.has(&"turret") else &"head"
	for part: StringName in nodes:
		if sheet.has_part(part):
			made += await _frames(model.art_id, sheet, part, nodes[part])
	for element: StringName in BakeBuilding.ELEMENTS:
		if model.art_model != "" and sheet.has_part(element):
			made += await _element(model, sheet, materials, element)
	if _opts.has("composite") and nodes.has(&"hull") and nodes.has(seat):
		made += await _composite(model.art_id, sheet, nodes[&"hull"], nodes[seat], seat)
	for node: Node3D in nodes.values():
		node.free()
	return made


## `bake_info.json`, what the post needs: the bake scale and the shadow band's alpha, read from the
## frozen same-scene bands (never typed here), and the renderer stamp.
func _write_info() -> void:
	var info: Dictionary = {
		"scale": int(_opts.scale), "shadow_alpha": _shadow_alpha(), "renderer": stamp()
	}
	var file: FileAccess = FileAccess.open(
		String(_opts.out).path_join("bake_info.json"), FileAccess.WRITE
	)
	file.store_string(JSON.stringify(info, "\t", true) + "\n")


## The midpoint of the frozen same-scene `shadow_alpha` band.
func _shadow_alpha() -> float:
	var bands: SameSceneBands = load("res://tools/artgen/same_scene.tres") as SameSceneBands
	return snappedf((bands.shadow_alpha.x + bands.shadow_alpha.y) * 0.5, 0.001)


## The shadow frame (ADR 0053 section 5): the model's solid parts flattened along +gx by
## `ArtShadow.REACH` per tile of height, unlit black and opaque; the post sets its alpha. Done in
## the bake because the geometry is only here.
func _shadow(model: DetailModel, sheet: IsoSheetDef) -> int:
	if not sheet.has_part(&"shadow") or _parts(model, sheet).has(&"shadow"):
		return 0
	var flat: BakeMesh = BakeMesh.new(model.art_id)
	flat.reach = ArtShadow.REACH
	if model.art_model != "":
		BakeBuilding.build(load(model.art_model) as ArtModel, model, &"shadow", flat)
	else:
		for part: StringName in model.part_names():
			if part != &"dmg2" and part not in BakeBuilding.ELEMENTS:
				model.build(part, flat)
	var black: StandardMaterial3D = StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var materials: Dictionary = {}
	for name: StringName in flat.batches:
		materials[name] = black
	var node: Node3D = flat.to_node(materials, false)
	if node == null:
		return 0
	var made: int = await _frames(model.art_id, sheet, &"shadow", node)
	node.free()
	return made


## The parts the model is built in: a building's (`art_model` set) are its sheet's body, its head or
## turret (baked in every direction the sheet has, as a unit's; P646b) and its damage part, from its
## `ArtModel` with the detail on it; any other model's are its pieces' parts.
func _parts(model: DetailModel, sheet: IsoSheetDef) -> Array[StringName]:
	if model.art_model == "":
		return model.part_names()
	var found: Array[StringName] = []
	for part: StringName in [&"hull", &"head", &"turret", &"dmg2", ArtModel.HEAD_DMG2]:
		if sheet.has_part(part):
			found.append(part)
	return found


func _build(model: DetailModel, part: StringName, mesh: BakeMesh) -> void:
	if model.art_model == "":
		model.build(part, mesh)
	else:
		BakeBuilding.build(load(model.art_model) as ArtModel, model, part, mesh)


## A building's element `part` (`anim`, a door: `BakeBuilding.ELEMENTS`), one frame per pose frame
## of its `ArtModel` (`<id>_<part>_f<N>`), on the sheet's canvas of that part: the element alone, as
## the generator draws it over the body.
func _element(
	model: DetailModel, sheet: IsoSheetDef, materials: Dictionary, part: StringName
) -> int:
	var art: ArtModel = load(model.art_model) as ArtModel
	var size: Vector2i = sheet.frame_size(part)
	var origin: Vector2i = sheet.origin(part)
	var made: int = 0
	for frame: int in art.frames(part):
		var mesh: BakeMesh = BakeMesh.new(model.art_id)
		BakeBuilding.build(art, model, part, mesh, frame)
		var node: Node3D = mesh.to_node(materials)
		if node == null:
			push_error("bake_model refuses " + mesh.cap_error())
			return made
		node.rotation.y = -deg_to_rad(ArtGen.yaw(6))
		_rig.set_node(node)
		var image: Image = await _rig.render(size.x, size.y, origin.x, origin.y, _scale())
		var name: String = "%s_%s_f%d.png" % [model.art_id, part, frame]
		made += 1 if image.save_png(String(_opts.out).path_join(name)) == OK else 0
		_rig.clear()
		node.free()
	return made


func _dirs(sheet: IsoSheetDef, part: StringName) -> Array[int]:
	var wanted: PackedStringArray = String(_opts.dirs).split(",")
	var found: Array[int] = []
	for d: int in sheet.directions(part):
		if _opts.dirs == "all" or str(d) in wanted or d < 0:
			found.append(d)
	return found


## A part's frames on its sheet canvas. A damage patch is drawn at `IsoAtlas.part_factor` of it
## (ADR 0053 section 7): the model and the canvas scaled alike, so the posted frame is the canvas
## at that factor, as the atlas rasterises an SVG patch.
func _frames(id: StringName, sheet: IsoSheetDef, part: StringName, node: Node3D) -> int:
	var factor: float = IsoAtlas.part_factor(part)
	var size: Vector2i = Vector2i((Vector2(sheet.frame_size(part)) * factor).round())
	var origin: Vector2 = Vector2(sheet.origin(part)) * factor
	var made: int = 0
	node.scale = Vector3.ONE * factor
	_rig.set_node(node)
	for d: int in _dirs(sheet, part):
		node.rotation.y = -deg_to_rad(ArtGen.yaw(6 if d < 0 else d))
		var image: Image = await _rig.render(size.x, size.y, origin.x, origin.y, _scale())
		made += _save(image, id, part, d)
	return made


func _composite(
	id: StringName, sheet: IsoSheetDef, hull: Node3D, top: Node3D, seat: StringName
) -> int:
	_rig.clear()
	var both: Node3D = Node3D.new()
	both.add_child(hull)
	both.add_child(top)
	_rig.set_node(both)
	var hull_at: Vector2 = Vector2(sheet.origin(&"hull"))
	var hull_size: Vector2 = Vector2(sheet.frame_size(&"hull"))
	var top_size: Vector2 = Vector2(sheet.frame_size(seat))
	var made: int = 0
	for d: int in _dirs(sheet, &"hull"):
		# The seat's canvas corner from the hull's ground point, art px.
		var corner: Vector2 = sheet.mount(maxi(d, 0)) - Vector2(sheet.origin(seat))
		var low: Vector2 = Vector2(minf(-hull_at.x, corner.x), minf(-hull_at.y, corner.y)).floor()
		var high: Vector2 = Vector2(
			maxf(hull_size.x - hull_at.x, corner.x + top_size.x),
			maxf(hull_size.y - hull_at.y, corner.y + top_size.y)
		)
		var yaw: float = -deg_to_rad(ArtGen.yaw(6 if d < 0 else d))
		hull.rotation.y = yaw
		top.rotation.y = yaw
		top.position = BakeRig.seat(sheet.mount(maxi(d, 0)))
		var canvas: Vector2 = (high - low).ceil()
		var image: Image = await _rig.render(int(canvas.x), int(canvas.y), -low.x, -low.y, _scale())
		made += _save(image, id, &"both", d)
	return made


func _scale() -> float:
	return float(_opts.scale)


func _save(image: Image, id: StringName, part: StringName, d: int) -> int:
	var name: String = "%s_%s%s.png" % [id, part, "" if d < 0 else "_d%02d" % d]
	if save_frame(image, String(_opts.out).path_join(name)):
		return 1
	_save_failed = true
	return 0


## Saves `image` to `path`; a failed save prints `who`, the file and the error and returns false.
static func save_frame(image: Image, path: String, who: String = "bake_model") -> bool:
	var err: Error = image.save_png(path)
	if err != OK:
		printerr("%s: FAILED to save %s (%s)" % [who, path, error_string(err)])
		return false
	return true
