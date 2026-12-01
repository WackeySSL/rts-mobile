extends SceneTree
## The effect flipbooks' bake entry (ADR 0059 section 3, plan row P760): renders one
## `BakeFxModel` with `fx_volume.gdshader` on the buildings' rig (`BakeRig`: the orthographic iso
## camera, the sun's direction, colour and energy, the fill as the sky term), one raw frame per
## age: `<out>/<id>_fNN.png` at `--scale` texels per texel, the model's anchor (its base) on the
## frame's model origin. `bake_info.json` is what `post.py` needs; `fx_strip.py` then lays the
## posted frames in one strip. Run by `scripts/prerender.sh --fx` under xvfb on Forward+:
##   --model res://assets/art/models/fx/<id>_fx.tres  --out DIR  [--scale 4]
## Exit 0 done, 1 a frame or the model failed, 2 usage.

const BakeModel: GDScript = preload("res://tools/prerender/bake_model.gd")
const SHADER: String = "res://tools/prerender/fx_volume.gdshader"
const DEFAULT_SCALE: int = 4
## The sky term: the rig's fill at its energy, as the buildings' ambient (`BakeRig.setup`).
const SKY_ENERGY: float = 0.35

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
	if not (_opts.has("model") and _opts.has("out")) or int(_opts.scale) < 1:
		printerr("bake_fx: --model and --out are required, --scale is 1 or more")
		quit(2)
		return
	var model: BakeFxModel = BakeFxModel.read(_opts.model)
	var problems: PackedStringArray = model.problems() if model != null else ["no fx model"]
	if not problems.is_empty():
		printerr("bake_fx: ", ", ".join(problems))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_opts.out)
	_rig = BakeRig.new()
	root.add_child(_rig)
	_rig.setup(false)
	print("bake_fx: renderer ", BakeModel.stamp())
	var made: int = await _bake(model)
	_rig.free()
	if made != model.frames:
		printerr("bake_fx: %s FAILED, %d of %d frames saved" % [model.fx_id, made, model.frames])
		quit(1)
		return
	_write_info()
	print("bake_fx: %s, %d frames in %s" % [model.fx_id, made, _opts.out])
	quit(0)


func _bake(model: BakeFxModel) -> int:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(SHADER) as Shader
	var sun: Color = BakeRig.SUN_COLOUR.srgb_to_linear() * BakeRig.SUN_ENERGY
	var sky: Color = BakeRig.FILL_COLOUR.srgb_to_linear() * SKY_ENERGY
	var tint: Color = model.albedo.srgb_to_linear()
	var params: Dictionary = {
		"sun_dir": BakeMesh.to_godot(BakeRig.sun_grid()).normalized(),
		"sun_light": Vector3(sun.r, sun.g, sun.b),
		"sky_light":
		Vector3(sky.r * model.shade_tint.r, sky.g * model.shade_tint.g, sky.b * model.shade_tint.b),
		"albedo": Vector3(tint.r, tint.g, tint.b),
		"density": model.density,
		"noise_scale": model.noise_scale,
		"warp": model.warp,
		"fade": model.fade,
		"seed": float(model.seed % 1000) / 1000.0,
	}
	for key: String in params:
		material.set_shader_parameter(key, params[key])
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.material_override = material
	_rig.set_node(box)
	var unit: float = 1.0 / BakeRig.px_per_unit()  # World units per texel at the camera.
	var up: Vector3 = BakeRig.screen_axes()[1]
	var at: Vector2 = model.anchor_px()
	var made: int = 0
	for frame: int in model.frames:
		var t: float = float(frame) / float(maxi(model.frames - 1, 1))
		var radius: float = model.radius_px(t) * unit
		# The centre lifted screen-up by its lift: the sphere's silhouette sits on the anchor.
		var centre: Vector3 = up * (model.lift_px(t) * unit)
		box.position = centre
		box.scale = Vector3.ONE * radius * 2.0 * 1.7
		material.set_shader_parameter("centre", centre)
		material.set_shader_parameter("radius", radius)
		material.set_shader_parameter("age", t)
		material.set_shader_parameter("erosion", lerpf(model.erosion.x, model.erosion.y, t))
		var image: Image = await _rig.render(model.cell, model.cell, at.x, at.y, float(_opts.scale))
		var name: String = "%s_f%02d.png" % [model.fx_id, frame]
		made += 1 if image.save_png(String(_opts.out).path_join(name)) == OK else 0
	_rig.clear()
	box.free()
	return made


## `bake_info.json` for `post.py`: the bake scale (a puff has no shadow frame).
func _write_info() -> void:
	var info: Dictionary = {
		"scale": int(_opts.scale), "shadow_alpha": 0.0, "renderer": BakeModel.stamp()
	}
	var path: String = String(_opts.out).path_join("bake_info.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error(
			"bake_fx: cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())]
		)
		return
	file.store_string(JSON.stringify(info, "\t", true) + "\n")
