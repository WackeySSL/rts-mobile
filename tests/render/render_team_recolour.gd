extends SceneTree
## The render test of ADR 0053 section 9 (plan row P644a): `TeamRecolourPass` against its twin
## `TeamRecolour`, on a real renderer. CI only, through scripts/ci/run-render-tests.sh, under
## xvfb-run with the Compatibility renderer (`--rendering-driver opengl3`) on the runner's Mesa.
##
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 \
##        --rendering-method gl_compatibility -s res://tests/render/render_team_recolour.gd
## Per fixture frame and target colour, the GPU result must equal the twin's to at most 1/255 in
## every channel (alpha included), through both the sync (`force_draw`) and the awaited path, and no
## recoloured sentinel tone may stay magenta. Prints one `render_team_recolour:` line per case and
## a last line `render_team_recolour: OK <n> cases` or `FAIL`; the exit code is 0 only on OK.
##
## This is a plain script and no GdUnitTestSuite on purpose, like the sanitizer's dump step:
## run-tests.sh gives gdUnit4 every .gd below tests/, and gdUnit4 drops a script with no suite base.

const DIR: String = "res://tests/art/fixtures/prerender/recolour/"
const CROPS: Array[String] = ["hull", "dome"]
const TARGETS: Dictionary[String, Color] = {
	"signal": Color("#E8681F"),
	"kobolt": Color("#3F6FE0"),
}
const MAX_DIFF: int = 1

var _cases: int = 0
var _failed: int = 0


func _initialize() -> void:
	var pass_node: TeamRecolourPass = TeamRecolourPass.new()
	root.add_child(pass_node)
	await process_frame  # The node is in the tree from the first frame on.
	if not TeamRecolourPass.available():
		_fail(
			"no renderer: the display server is %s (run under xvfb-run)" % DisplayServer.get_name()
		)
		_finish()
		return
	print(
		(
			"render_team_recolour: renderer %s, %s"
			% [
				RenderingServer.get_current_rendering_driver_name(),
				RenderingServer.get_video_adapter_name()
			]
		)
	)
	for crop: String in CROPS:
		var src: Image = Image.new()
		src.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + "src_%s.png" % crop))
		if src.is_empty():
			_fail("missing fixture src_%s.png" % crop)
			continue
		src.convert(Image.FORMAT_RGBA8)
		for target_name: String in TARGETS:
			var target: Color = TARGETS[target_name]
			var twin: Image = TeamRecolour.recolour(src, target)
			var now: Image = pass_node.recolour(src, target)
			_compare("sync %s %s" % [crop, target_name], now, twin, pass_node)
			var later: Image = await pass_node.recolour_async(src, target)
			_compare("async %s %s" % [crop, target_name], later, twin, pass_node)
	_check_pure_key(pass_node)
	_finish()


## A strip of the sentinel's three tones: after the pass no pixel may still be magenta.
func _check_pure_key(pass_node: TeamRecolourPass) -> void:
	var strip: Image = Image.create(3, 2, false, Image.FORMAT_RGBA8)
	for i: int in 3:
		strip.set_pixel(i, 1, [Color("#F07AF0"), Color("#D234D2"), Color("#9A1F9A")][i])
	var out: Image = pass_node.recolour(strip, Color("#E8681F"))
	var twin: Image = TeamRecolour.recolour(strip, Color("#E8681F"))
	_compare("sentinel tones", out, twin, pass_node)
	for i: int in 3:
		var c: Color = out.get_pixel(i, 1)
		if c.g > minf(c.r, c.b) - 0.05 and c.b > 0.5:
			_fail("sentinel tone %d is still magenta: %s" % [i, c.to_html()])


func _compare(label: String, got: Image, want: Image, pass_node: TeamRecolourPass) -> void:
	_cases += 1
	if not pass_node.used_gpu:
		_fail("%s: the GPU pass did not run (the twin answered)" % label)
		return
	if got == null or got.get_size() != want.get_size():
		_fail("%s: wrong size" % label)
		return
	got.convert(Image.FORMAT_RGBA8)
	var a: PackedByteArray = got.get_data()
	var b: PackedByteArray = want.get_data()
	var worst: int = 0
	var over: int = 0
	for i: int in len(a):
		var diff: int = absi(a[i] - b[i])
		worst = maxi(worst, diff)
		if diff > MAX_DIFF:
			over += 1
	print(
		(
			"render_team_recolour: %s: max channel diff %d/255, %d bytes over %d"
			% [label, worst, over, MAX_DIFF]
		)
	)
	if over > 0:
		_fail("%s: the shader differs from the twin by %d/255" % [label, worst])


func _fail(message: String) -> void:
	_failed += 1
	printerr("render_team_recolour: FAIL ", message)


func _finish() -> void:
	if _failed == 0:
		print("render_team_recolour: OK %d cases" % _cases)
	else:
		print("render_team_recolour: FAIL %d of %d cases" % [_failed, _cases])
	quit(0 if _failed == 0 else 1)
