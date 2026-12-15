extends Node
## Developer and CI tool (plan row P780, ADR 0059 section 4): the FX page's memory for CI's report.
## It builds the page as the game does (`FxPage.build` of the baked flipbook strips, the life and
## effects art and the projectile frames) and prints one line per number, report only:
##   godot --headless --path . res://tools/capture/fx_budget.tscn -- --report
## (a scene, not -s: the classes it loads name the autoloads, which -s does not start).
## - `fx_budget: page <w>x<h>, <bytes> bytes RGBA8 (at most 2048x1024)`;
## - `fx_budget: flipbooks <n> strips, <bytes> bytes raw (budget 3.4 MiB raw)`: the strips' own
##   RGBA8 bytes, the number ADR 0059 section 4 budgets;
## - `fx_budget: left out <names>` when a strip did not fit or was missing (then it exits 1).
## Without `--report` it does nothing, so the scene scan can open it. Not part of the game:
## `tools/capture/` is left out of every export preset.

const BUDGET_RAW_BYTES: int = 3565158  ## 3.4 MiB, ADR 0059 section 4.
const RGBA8: int = 4
const REPORT_ARG: String = "--report"


func _ready() -> void:
	if not OS.get_cmdline_user_args().has(REPORT_ARG):
		print("fx_budget: pass --report after -- to print the FX budget")
		return
	var strips: Dictionary[StringName, Image] = FxPage.load_strips()
	var page: FxPage = FxPage.build(strips)
	var size: Vector2i = page.size()
	print(
		(
			"fx_budget: page %dx%d, %d bytes RGBA8 (at most %dx%d)"
			% [size.x, size.y, size.x * size.y * RGBA8, FxPage.MAX_SIZE.x, FxPage.MAX_SIZE.y]
		)
	)
	var raw: int = 0
	var count: int = 0
	for kind: StringName in strips:
		var image: Image = strips[kind]
		if image != null:
			raw += image.get_width() * image.get_height() * RGBA8
			count += 1
	print(
		(
			"fx_budget: flipbooks %d strips, %d bytes raw (budget %d bytes, 3.4 MiB raw)"
			% [count, raw, BUDGET_RAW_BYTES]
		)
	)
	var left: Array[StringName] = page.left_out()
	if not left.is_empty():
		print("fx_budget: left out %s" % ", ".join(left))
	get_tree().quit(0 if left.is_empty() and raw <= BUDGET_RAW_BYTES else 1)
