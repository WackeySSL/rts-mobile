extends SceneTree
## SPIKE (FX1, not for merge): bakes route B's flipbook atlas and the crater and scorch decals with
## the rig of the buildings (`BakeRig`: its orthographic iso camera and its sun):
##   xvfb-run -a godot --path . --rendering-method forward_plus --rendering-driver vulkan \
##     --script res://tools/prerender/bake_fx1.gd -- --out=<dir> [--only=book|decals]
## Writes `<out>/fx1_book.png` (rows smoke, soot, dust, fire, glow, blast; `FRAMES` frames of
## `CELL` px each; the fire row loops) and `<out>/fx1_crater.png`, `<out>/fx1_scorch.png`. The
## volumes are `fx1_volume.gdshader` in a cube; the decals are a heightfield mesh of a crater with
## thrown earth and debris, lit and shadowed by the rig's sun. Our own models and code only.

const CELL: int = 64
const FRAMES: int = 16
const ROWS: int = 6
const SCALE: float = 3.0  ## Texels per atlas px while rendering; box-filtered down after.
const FIRE: int = 3
const GLOW: int = 4
const FIRE_FOOT: float = 0.06  ## How far up the fire volume its heat starts (0 to 1).
const CRATER_PX: Vector2i = Vector2i(192, 112)
const SCORCH_PX: Vector2i = Vector2i(64, 40)

var _rig: BakeRig
var _out: String = ""
var _only: String = ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	if _out.is_empty():
		push_error("bake_fx1: --out=<dir>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_rig = BakeRig.new()
	root.add_child(_rig)
	_rig.setup(false)
	print(
		"bake_fx1: ",
		RenderingServer.get_video_adapter_name(),
		" ",
		RenderingServer.get_current_rendering_method()
	)
	if _only != "decals":
		await _book()
	if _only != "book":
		await _decal(false)
		await _decal(true)
	quit(0)


func _sun_world() -> Vector3:
	return BakeMesh.to_godot(BakeRig.sun_grid()).normalized()


func _book() -> void:
	var cube: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	cube.mesh = box
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://tools/prerender/fx1_volume.gdshader") as Shader
	var sun: Color = BakeRig.SUN_COLOUR * BakeRig.SUN_ENERGY
	material.set_shader_parameter(&"sun_dir", _sun_world())
	material.set_shader_parameter(&"sun_col", Vector3(sun.r, sun.g, sun.b) * 1.1)
	var fill: Color = BakeRig.FILL_COLOUR
	material.set_shader_parameter(
		&"sky_col", Vector3(fill.r, fill.g, fill.b) * 0.2 + Vector3.ONE * 0.2
	)
	cube.material_override = material
	_rig.set_node(cube)
	# The cube spans the cell: the camera's height is CELL / px_per_unit units.
	var units: float = float(CELL) / BakeRig.px_per_unit()
	var atlas: Image = Image.create(CELL * FRAMES, CELL * ROWS, false, Image.FORMAT_RGBA8)
	for row: int in ROWS:
		var stretch: Vector3 = Vector3.ONE * units * 0.38  # Room for the puff to grow.
		if row == FIRE:
			stretch = Vector3(units * 0.3, units * 0.48, units * 0.3)
		elif row == GLOW:
			stretch = Vector3(units * 0.48, units * 0.48, units * 0.48)
		cube.scale = stretch
		cube.position = Vector3.ZERO
		material.set_shader_parameter(&"kind", row)
		for frame: int in FRAMES:
			var t: float = float(frame) / float(FRAMES - 1)
			if row == FIRE:
				t = float(frame) / float(FRAMES)  # A loop: the last frame leads into the first.
			material.set_shader_parameter(&"age", t)
			material.set_shader_parameter(&"seed", 0.37 + 0.11 * row)
			var image: Image = await _rig.render(CELL, CELL, CELL * 0.5, CELL * 0.5, SCALE)
			image.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
			atlas.blit_rect(image, Rect2i(0, 0, CELL, CELL), Vector2i(frame * CELL, row * CELL))
		print("bake_fx1: row %d done" % row)
	atlas.save_png(_out.path_join("fx1_book.png"))
	_write_anchors(atlas)
	_rig.clear()
	cube.free()


## The book's manifest, `fx1_book.json`: per row, the anchor (cell px) a puff is placed by and
## the size of what any frame of it shows. A fire's anchor is the bottom of its visible flame (its
## foot sits on the burning point), every other row's the centre of mass of its alpha.
func _write_anchors(atlas: Image) -> void:
	var rows: Array = []
	for row: int in ROWS:
		var low: Vector2i = Vector2i(CELL, CELL)
		var high: Vector2i = Vector2i(-1, -1)
		var mass: float = 0.0
		var centre: Vector2 = Vector2.ZERO
		for frame: int in FRAMES:
			for y: int in CELL:
				for x: int in CELL:
					var a: float = atlas.get_pixel(frame * CELL + x, row * CELL + y).a
					if a < 0.06:
						continue
					low = Vector2i(mini(low.x, x), mini(low.y, y))
					high = Vector2i(maxi(high.x, x), maxi(high.y, y))
					mass += a
					centre += Vector2(x + 0.5, y + 0.5) * a
		centre /= maxf(mass, 0.0001)
		var anchor: Vector2 = centre
		var shown: Vector2 = Vector2(high - low + Vector2i.ONE)
		if row == FIRE:  # The foot: the volume's bottom centre, where the heat starts, on screen.
			var units: float = float(CELL) / BakeRig.px_per_unit()
			var foot: Vector3 = Vector3(0.0, -units * 0.48 * (1.0 - 2.0 * FIRE_FOOT), 0.0)
			var up: Vector3 = BakeRig.screen_axes()[1]
			anchor = Vector2(CELL * 0.5, CELL * 0.5 - foot.dot(up) * BakeRig.px_per_unit())
			shown.y = anchor.y - float(low.y)
		rows.append({"anchor": [anchor.x, anchor.y], "shown": [shown.x, shown.y]})
		print("bake_fx1: row %d anchor %s shown %s" % [row, anchor, shown])
	var data: Dictionary = {"cell": CELL, "frames": FRAMES, "rows": rows}
	var file: FileAccess = FileAccess.open(_out.path_join("fx1_book.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


## A crater (or, `small`, a shell's scorch): a heightfield bowl with a raised rim of thrown earth,
## scorched dark in the pit and fading into the ground at its edge, with a few debris blocks.
func _decal(small: bool) -> void:
	var px: Vector2i = SCORCH_PX if small else CRATER_PX
	var radius: float = (float(px.x) * 0.5) / (2.0 * float(IsoProjection.HALF_W)) * 0.72
	var node: Node3D = Node3D.new()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = _crater_mesh(radius, small)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mat.roughness = 1.0
	mesh.material_override = mat
	node.add_child(mesh)
	if not small:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 6011
		var rock: StandardMaterial3D = StandardMaterial3D.new()
		rock.albedo_color = Color(0.30, 0.27, 0.23)
		rock.roughness = 1.0
		for i: int in 22:
			var chunk: MeshInstance3D = MeshInstance3D.new()
			var cube: BoxMesh = BoxMesh.new()
			var s: float = rng.randf_range(0.015, 0.035) * radius
			cube.size = Vector3(s * 1.4, s, s * 1.1)
			chunk.mesh = cube
			chunk.material_override = rock
			var ang: float = rng.randf() * TAU
			var dist: float = rng.randf_range(0.62, 0.95) * radius
			chunk.position = Vector3(
				cos(ang) * dist, s * 0.3 + _height(dist / radius, ang) * radius, sin(ang) * dist
			)
			chunk.rotation = Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)
			node.add_child(chunk)
	_rig.set_node(node)
	var image: Image = await _rig.render(px.x, px.y, px.x * 0.5, px.y * 0.5, SCALE)
	image.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(_out.path_join("fx1_scorch.png" if small else "fx1_crater.png"))
	_rig.clear()
	node.free()


## The ground's height at `r` (0 the centre, 1 the edge) and angle `ang`, in radii.
func _height(r: float, ang: float) -> float:
	var wobble: float = 0.06 * sin(ang * 5.0 + 1.3) + 0.04 * sin(ang * 9.0 + 0.4)
	var inner: float = clampf(r / (0.56 + wobble), 0.0, 1.0)
	var bowl: float = -0.15 * (1.0 - inner * inner) * (1.0 - inner * inner)
	var rim: float = 0.07 * exp(-pow((r - 0.58 - wobble) / 0.12, 2.0))
	var ejecta: float = 0.025 * exp(-pow((r - 0.75) / 0.2, 2.0)) * (0.6 + 0.4 * sin(ang * 13.0))
	var px: float = cos(ang) * r
	var pz: float = sin(ang) * r
	var lumps: float = (
		0.014 * sin(px * 19.0 + 1.1) * sin(pz * 23.0 + 0.3)
		+ 0.008 * sin(px * 41.0 - pz * 13.0) * sin(pz * 37.0 + px * 7.0)
	)
	return bowl + rim + ejecta + lumps


func _crater_mesh(radius: float, small: bool) -> ArrayMesh:
	var rings: int = 40
	var spokes: int = 96
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var depth: float = 0.35 if small else 1.0
	for ring: int in rings:
		for spoke: int in spokes:
			var quad: Array[Vector2i] = [
				Vector2i(ring, spoke),
				Vector2i(ring + 1, spoke),
				Vector2i(ring + 1, spoke + 1),
				Vector2i(ring, spoke + 1),
			]
			for corner: int in [0, 1, 2, 0, 2, 3]:
				var r: float = float(quad[corner].x) / float(rings)
				var ang: float = float(quad[corner].y) / float(spokes) * TAU
				var h: float = _height(r, ang) * depth
				st.set_color(_ground_colour(r, ang, small))
				st.add_vertex(Vector3(cos(ang) * r * radius, h * radius, sin(ang) * r * radius))
	st.generate_normals()
	return st.commit()


func _ground_colour(r: float, ang: float, small: bool) -> Color:
	var grain: float = 0.5 + 0.5 * sin(ang * 23.0 + r * 31.0) * sin(ang * 7.0 - r * 17.0)
	var ground: Color = Color(0.58, 0.55, 0.40)  # The map's grass-ochre, so the edge melts in.
	var earth: Color = Color(0.46, 0.36, 0.25).lerp(Color(0.38, 0.30, 0.21), grain)
	var scorch: Color = Color(0.09, 0.08, 0.07).lerp(Color(0.16, 0.13, 0.10), grain)
	var c: Color = earth
	var burnt: float = 1.0 - smoothstep(0.25, 0.62 if not small else 0.85, r)
	c = c.lerp(scorch, burnt)
	c = c.lerp(ground, smoothstep(0.7, 1.0, r))
	c.a = 1.0 - smoothstep(0.78, 1.0, r)
	if small:
		c.a = (1.0 - smoothstep(0.45, 1.0, r)) * 0.9
	return c
