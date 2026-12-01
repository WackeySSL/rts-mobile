extends SceneTree
## The crater sheet's bake entry (ADR 0059 section 3, plan row P761): renders each
## `BakeCraterModel` (a heightfield on a square grid mesh, vertex coloured, with its debris blocks)
## on the buildings' rig (`BakeRig`: the orthographic iso camera, the sun and its shadow, the fill
## and the sky), one raw frame per model: `<out>/<id>.png` at `--scale` texels per art px, the
## model's origin on its anchor. It checks the models against the game's table (`CraterRegions`)
## first and writes `sheet.json` (the table's rects) for `crater_sheet.py` and `bake_info.json`
## for `post.py`. Run by `scripts/prerender.sh --crater` under xvfb on Forward+:
##   --models res://a.tres,res://b.tres  --out DIR  [--scale 4]
## Exit 0 done, 1 a model or a frame failed, 2 usage.

const BakeModel: GDScript = preload("res://tools/prerender/bake_model.gd")
const DEFAULT_SCALE: int = 4
## The heightfield's square reaches this far past the ground circle, fractions of its radius.
const SPAN: float = 1.02

var _opts: Dictionary = {"scale": str(DEFAULT_SCALE)}
var _rig: BakeRig


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in args.size():
		if args[i].begins_with("--"):
			var flag: bool = i + 1 >= args.size() or args[i + 1].begins_with("--")
			_opts[args[i].trim_prefix("--")] = "" if flag else args[i + 1]
	if not (_opts.has("models") and _opts.has("out")) or int(_opts.scale) < 1:
		printerr("bake_crater: --models and --out are required, --scale is 1 or more")
		quit(2)
		return
	var models: Array[BakeCraterModel] = []
	var problems: PackedStringArray = PackedStringArray()
	for path: String in String(_opts.models).split(",", false):
		var model: BakeCraterModel = BakeCraterModel.read(path)
		if model == null:
			problems.append("%s: no crater model" % path)
			continue
		problems.append_array(model.problems())
		models.append(model)
	problems.append_array(
		BakeCraterModel.table_problems(
			models, CraterRegions.RECTS, CraterRegions.ANCHORS, CraterRegions.GROUND
		)
	)
	if not problems.is_empty():
		printerr("bake_crater: ", ", ".join(problems))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_opts.out)
	_rig = BakeRig.new()
	root.add_child(_rig)
	_rig.setup(false)
	print("bake_crater: renderer ", BakeModel.stamp())
	var made: int = 0
	for model: BakeCraterModel in models:
		made += 1 if await _bake(model) else 0
	_rig.free()
	if made != models.size():
		printerr("bake_crater: FAILED, %d of %d frames saved" % [made, models.size()])
		quit(1)
		return
	_write_info()
	print("bake_crater: %d models, %d frames in %s" % [models.size(), made, _opts.out])
	quit(0)


func _bake(model: BakeCraterModel) -> bool:
	var node: Node3D = build(model)
	_rig.set_node(node)
	var image: Image = await _rig.render(
		model.cell.x, model.cell.y, model.anchor.x, model.anchor.y, float(_opts.scale)
	)
	_rig.clear()
	node.free()
	var name: String = "%s.png" % model.crater_id
	return image.save_png(String(_opts.out).path_join(name)) == OK


## The model's scene: the heightfield mesh and its debris, origin on the pit's ground point, in
## Godot's frame (X, Y, Z) = (gx, z, gy), tiles.
static func build(model: BakeCraterModel) -> Node3D:
	var node: Node3D = Node3D.new()
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = mesh(model)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	paint.roughness = 1.0
	ground.material_override = paint
	node.add_child(ground)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = model.seed
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.albedo_color = model.rock
	stone.roughness = 1.0
	var radius: float = model.radius_tiles()
	for i: int in model.debris:
		var chunk: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		var s: float = rng.randf_range(0.015, 0.035) * radius
		box.size = Vector3(s * 1.4, s, s * 1.1)
		chunk.mesh = box
		chunk.material_override = stone
		var ang: float = rng.randf() * TAU
		var dist: float = rng.randf_range(0.62, 0.9)
		var x: float = cos(ang) * dist
		var z: float = sin(ang) * dist
		chunk.position = Vector3(x * radius, s * 0.3 + model.height(x, z) * radius, z * radius)
		chunk.rotation = Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)
		node.add_child(chunk)
	return node


## The heightfield as a square grid of `model.grid` cells a side over the ground circle and a
## little past it; a quad whose four corners are all see-through is left out.
static func mesh(model: BakeCraterModel) -> ArrayMesh:
	var n: int = model.grid
	var radius: float = model.radius_tiles()
	var points: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	for j: int in n + 1:
		for i: int in n + 1:
			var x: float = (float(i) / float(n) * 2.0 - 1.0) * SPAN
			var z: float = (float(j) / float(n) * 2.0 - 1.0) * SPAN
			points.append(Vector3(x, model.height(x, z), z) * radius)
			colours.append(model.colour(x, z))
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in n:
		for i: int in n:
			var a: int = j * (n + 1) + i
			var quad: PackedInt32Array = [a, a + 1, a + n + 1, a + n + 2]
			var seen: bool = false
			for k: int in quad:
				seen = seen or colours[k].a > 0.0
			if not seen:
				continue
			for k: int in [quad[0], quad[1], quad[2], quad[1], quad[3], quad[2]]:
				tool.set_color(colours[k])
				tool.add_vertex(points[k])
	tool.generate_normals()
	return tool.commit()


## `bake_info.json` for `post.py` (a crater has no shadow frame) and `sheet.json` for
## `crater_sheet.py`: the sheet's size and each id's rect, from `CraterRegions`.
func _write_info() -> void:
	var info: Dictionary = {
		"scale": int(_opts.scale), "shadow_alpha": 0.0, "renderer": BakeModel.stamp()
	}
	_write_json("bake_info.json", info)
	var cells: Dictionary = {}
	for id: StringName in CraterRegions.RECTS:
		var rect: Rect2i = CraterRegions.RECTS[id]
		cells[String(id)] = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	var sheet: Dictionary = {
		"name": CraterRegions.PATH.get_file(),
		"size": [CraterRegions.SIZE.x, CraterRegions.SIZE.y],
		"cells": cells,
	}
	_write_json("sheet.json", sheet)


func _write_json(name: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(String(_opts.out).path_join(name), FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t", true) + "\n")
