extends "res://game/view/art_gallery_life.gd"
## The Shots page of the art gallery (plan row P889, `docs/plans/2026-12-01-projectile-look.md`,
## STYLE.md "Combat effects"): the finished shot set, one still of each piece on grass (left half)
## and sand (right half) at the three camera zooms, built on first show from the same planners and
## data the match layers use, never from art of its own:
## - `Body`: each baked body (`FxPage` `proj/<kind>/<NN>`, `proj_px` wide) at four headings;
## - `Missile`: a missile in flight, the ground shadow of its climb (`proj_shadow`), the smoke
##   trail (`ProjectileTrail`), the body and the hot exhaust (`ProjectileExhaust`), at two headings;
## - `Shells`: a ground shell and an air shell, their hot streaks (`ShellStreak`);
## - `Tracer`: the plain tracer of the fighters (`tracer_plain`);
## - `Bomb`: the falling bomb (`BombFall`) at the release, mid-fall and near the landing;
## - `Muzzle` and `Impact`: the flashes (`FlashPlan.add_muzzle`, `add_impact`) at their first
##   moment, at the end of the hold and in the fade.
## The coded quads (exhaust, streaks, flashes) are painted into an `FxUber` item as in a match. A
## still shows what a moment looks like; motion (the flicker, the trail growing, the arc) is judged
## in a fight (the sandbox maps and the perf arena), and the shader's match time is fixed here. The
## page scrolls (drag it) and is view-only.

const IconsPage: GDScript = preload("res://game/view/art_gallery_icons.gd")
const LIFE: LifeSettings = preload("res://data/life_settings.tres")
const BODY_FRAMES: Array[int] = [0, 4, 8, 12]  ## Headings of a body row (every quarter turn).
## The two headings of a flight sample: the frames facing grid +x (down to the right on the
## screen) and grid -y (up to the right), as `UnitLayer.D_EAST` counts frames.
const FLIGHT_FRAMES: Array[int] = [6, 2]
const FLIGHT_WEAPON: Dictionary[StringName, StringName] = {
	&"breaker_missile": &"breaker_rocket", &"wildcatter_rocket": &"rocket"
}
const SHELL_WEAPONS: Array[StringName] = [&"tank_cannon", &"burst_stack_gun"]
const FULL_STEP_PX: float = 1000.0  ## A shell's move per tick: long, so the streak is its longest.
const MUZZLE_WEAPONS: Array[StringName] = [&"tank_cannon", &"rocket"]
const MUZZLE_AGES_MS: Array[int] = [0, 40, 70]  ## First moment, end of the hold, in the fade.
const IMPACT_AGES_MS: Array[int] = [0, 20, 50]
const BOMB_SHARES: Array[float] = [0.0, 0.5, 0.9]  ## Of the fall gone.
const CELL_PX: float = 12.0  ## Between two samples of a row.
const TILE_ROW_PX: float = 4.0  ## Margin above and under the samples of a row.
const SHADE_MS: float = 1000.0  ## The shader's match time in a still.

var _tex: Texture2D = null
var _uv: Rect2 = Rect2()
var _kinds: Array[StringName] = FxPage.PROJ_FACTION.keys()
var _effects: EffectsLayer = null  ## Only its tables (`flash_px`, `puff_px`, `tracer_color`).


## One stage of a row: a node at the row's ground line that scales with the zoom and draws what
## `plain` paints (sprites and lines); its `FxUber` child draws the coded quads.
class Stage:
	extends Node2D

	var plain: Callable = Callable()

	func _draw() -> void:
		if plain.is_valid():
			plain.call(self)


func _init() -> void:
	super()
	name = "ShotsPage"


func _build() -> void:
	var page: FxPage = FxPage.shared()
	_tex = page.texture()
	_uv = page.uv_region()
	_effects = EffectsLayer.new()
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "Rows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 0)
	scroll.add_child(rows)
	_row(rows, "Spacer", FIRST_TOP_PX)
	for kind: StringName in _kinds:
		_add_body_row(rows, page, kind)
	for kind: StringName in FLIGHT_WEAPON:
		_add_missile_row(rows, page, kind)
	_add_shell_row(rows)
	_add_tracer_row(rows)
	_add_bomb_row(rows, page)
	_add_flash_row(rows, "Muzzle", "muzzle flash: 0, 40, 70 ms (tank cannon, rocket)", true)
	_add_flash_row(rows, "Impact", "impact flash: 0, 20, 50 ms", false)
	_effects.free()
	_effects = null


## The rect of a body of `kind` drawn `proj_px` wide, centred, at its frame's own aspect.
func _body_rect(page: FxPage, kind: StringName) -> Rect2:
	var shown: Rect2 = page.proj_region(kind, 0)
	var wide: float = LIFE.proj_px.get(kind, shown.size.x * WorldSort.ART_SCALE)
	var tall: float = wide * shown.size.y / shown.size.x if shown.size.x > 0.0 else 0.0
	return Rect2(-0.5 * wide, -0.5 * tall, wide, tall)


func _add_body_row(rows: VBoxContainer, page: FxPage, kind: StringName) -> void:
	var rect: Rect2 = _body_rect(page, kind)
	var step: float = rect.size.x + CELL_PX
	var plain: Callable = func(item: CanvasItem) -> void:
		for index: int in BODY_FRAMES.size():
			var region: Rect2 = page.proj_region(kind, BODY_FRAMES[index])
			item.draw_set_transform(Vector2(0.5 * step + step * index, 0.0))
			item.draw_texture_rect_region(_tex, rect, region)
		item.draw_set_transform(Vector2.ZERO)
	var size: Vector2 = Vector2(step * BODY_FRAMES.size(), rect.size.y + 2.0 * TILE_ROW_PX)
	_add_row(
		rows,
		"Body" + String(kind).to_pascal_case(),
		"body %s: headings %s" % [kind, BODY_FRAMES],
		size,
		plain
	)


func _add_missile_row(rows: VBoxContainer, page: FxPage, kind: StringName) -> void:
	var names: Array[StringName] = _kinds
	var index: int = names.find(kind)
	var rect: Rect2 = _body_rect(page, kind)
	var natural: float = page.proj_region(kind, 0).size.x * WorldSort.ART_SCALE
	var exhaust: ProjectileExhaust = ProjectileExhaust.new(names)
	exhaust.ensure(FLIGHT_FRAMES.size())
	exhaust.refresh(LIFE)
	var trail: ProjectileTrail = ProjectileTrail.new(names, page)
	trail.ensure(FLIGHT_FRAMES.size(), LIFE.proj_trail_points)
	trail.refresh(LIFE)
	var arc: StringName = LIFE.proj_arc.get(FLIGHT_WEAPON[kind], &"")
	var high: float = LIFE.proj_arc_height.get(arc, Vector3.ZERO).y
	var shadow: Vector2 = LIFE.proj_shadow.get(arc, Vector2.ZERO)
	var life_ms: int = LIFE.proj_trail_ms.get(kind, 0)
	var span: float = float(LIFE.proj_trail_points) * LIFE.proj_trail_gap_px + rect.size.x
	var step: float = span + CELL_PX + 2.0 * LIFE.proj_trail_size.get(kind, Vector2.ZERO).y
	var heads: Array[Vector2] = []
	exhaust.begin()
	trail.begin()
	for sample: int in FLIGHT_FRAMES.size():
		var grid: float = float(FLIGHT_FRAMES[sample] - UnitLayer.D_EAST) * TAU / FxPage.PROJ_FRAMES
		var move: Vector2 = Vector2.from_angle(grid)
		var head: Vector2 = Vector2(step * sample + step - 0.5 * rect.size.x - CELL_PX, 0.0)
		heads.append(head)
		var back: Vector2 = ProjectileExhaust.nozzle_back(
			exhaust.tail_tiles(index),
			exhaust.rim_px(index),
			rect.size.x / natural,
			move.x,
			move.y,
			0.0
		)
		exhaust.add(head, back, index, sample)
		var path: Vector2 = -back.normalized() * LIFE.proj_trail_gap_px * 1.05
		var points: int = LIFE.proj_trail_points
		for puff: int in points:  # The nozzle's way, the oldest puff first, one ring's worth.
			var at: Vector2 = head + back - path * float(points - 1 - puff)
			var born: int = int(SHADE_MS) - life_ms * (points - 1 - puff) / points
			trail.emit(sample, sample + 1, index, at, 0, born)
	trail.plan(int(SHADE_MS), false, PackedInt32Array(), 0)
	var plain: Callable = func(item: CanvasItem) -> void:
		for head: Vector2 in heads:
			if shadow.x > 0.0:  # The climb's ground shadow, under the body (FxShadowCell).
				var wide: float = shadow.x
				item.draw_texture_rect_region(
					_tex,
					Rect2(head.x - 0.5 * wide, head.y + high - 0.25 * wide, wide, 0.5 * wide),
					page.region(FxPage.effects_key(&"shadow")),
					Color(1, 1, 1, shadow.y)
				)
		trail.paint(item, _tex)
		for sample: int in heads.size():
			var region: Rect2 = page.proj_region(kind, FLIGHT_FRAMES[sample])
			item.draw_set_transform(heads[sample])
			item.draw_texture_rect_region(_tex, rect, region)
		item.draw_set_transform(Vector2.ZERO)
	var coded: Callable = func(item: CanvasItem) -> void: exhaust.paint(item, _tex, _uv)
	var size: Vector2 = Vector2(step * heads.size(), 2.0 * high + 40.0)
	_add_row(
		rows,
		"Missile" + String(kind).to_pascal_case(),
		"%s in flight: shadow, smoke, body, exhaust" % kind,
		size,
		plain,
		coded
	)


func _add_shell_row(rows: VBoxContainer) -> void:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.weapon_ids = SHELL_WEAPONS.duplicate()
	var shells: ShellStreak = ShellStreak.new()
	shells.ensure(SHELL_WEAPONS.size() * 2)
	shells.ensure_weapons(SHELL_WEAPONS.size())
	shells.refresh(LIFE, snap)
	shells.begin()
	var step: float = 120.0
	for weapon: int in SHELL_WEAPONS.size():
		for heading: int in 2:
			var along: Vector2 = Vector2(
				IsoProjection.HALF_W, IsoProjection.HALF_H * (1.0 if heading == 0 else -1.0)
			)
			var head: Vector2 = Vector2(step * (weapon * 2 + heading) + step - 20.0, 0.0)
			shells.add(head, -along.normalized(), FULL_STEP_PX, weapon, weapon * 2 + heading)
	var coded: Callable = func(item: CanvasItem) -> void: shells.paint(item, _tex, _uv)
	_add_row(
		rows,
		"Shells",
		"shell streaks: ground (tank cannon), air (burst stack)",
		Vector2(step * 4.0, 60.0),
		Callable(),
		coded
	)


func _add_tracer_row(rows: VBoxContainer) -> void:
	var hot: Color = _effects.tracer_color.lerp(Color.WHITE, LIFE.tracer_plain_white)
	var width: float = EffectsLayer.TRACER_DP * IconsPage.PX_PER_DP
	var step: float = 100.0
	var plain: Callable = func(item: CanvasItem) -> void:
		for index: int in LIFE.tracer_plain.size():
			var from: Vector2 = Vector2(step * index + 12.0, -12.0)
			item.draw_line(from, from + Vector2(70.0, 24.0), hot, width)
	var label: String = "plain tracer, no outline: %s" % ", ".join(LIFE.tracer_plain)
	_add_row(rows, "Tracer", label, Vector2(step * LIFE.tracer_plain.size(), 40.0), plain)


func _add_bomb_row(rows: VBoxContainer, page: FxPage) -> void:
	var bombs: BombFall = BombFall.new(page)
	bombs.resize(BOMB_SHARES.size())
	bombs.refresh(LIFE)
	var kind: int = bombs.kind_index(&"bomb")
	var drop: float = AirLayer.DEFAULT_FLY_PX
	var step: float = 70.0
	bombs.begin()
	for slot: int in BOMB_SHARES.size():
		bombs.set_slot(slot, kind, Vector2.ZERO, Vector2(1000.0, -1000.0), 0)
		var from: Vector2 = Vector2(step * slot + 10.0, 0.0)
		bombs.plan(slot, from, from + Vector2(50.0, 0.0), drop, BOMB_SHARES[slot])
	var plain: Callable = func(item: CanvasItem) -> void: bombs.draw(item, _tex)
	_add_row(
		rows,
		"Bomb",
		"falling bomb at 0, 50 and 90 percent of the fall",
		Vector2(step * BOMB_SHARES.size() + 60.0, drop + 20.0),
		plain
	)


func _add_flash_row(rows: VBoxContainer, row_name: String, label: String, muzzle: bool) -> void:
	var flashes: FlashPlan = FlashPlan.new()
	var ages: Array[int] = MUZZLE_AGES_MS if muzzle else IMPACT_AGES_MS
	flashes.ensure(ages.size() * MUZZLE_WEAPONS.size() * 2)
	flashes.begin()
	var step: float = 90.0
	var seed_byte: int = 0
	for weapon: int in MUZZLE_WEAPONS.size() if muzzle else 1:
		var id: StringName = MUZZLE_WEAPONS[weapon]
		for index: int in ages.size():
			var at: Vector2 = Vector2(step * (weapon * ages.size() + index) + 30.0, 0.0)
			if muzzle:
				var alpha: float = EffectsLayer.hold_then_fade(
					ages[index], LIFE.muzzle_hold_ms, LIFE.muzzle_life_ms
				)
				var back: float = LIFE.muzzle_back_px.get(id, LIFE.muzzle_back_default_px)
				var side: float = _effects.flash_px.get(id, EffectsLayer.FLASH_DEFAULT_PX)
				var turn: float = IsoProjection.screen_angle(1.0, 0.0)
				flashes.add_muzzle(LIFE, at, turn, back, side, alpha, seed_byte)
			else:
				var alpha: float = EffectsLayer.hold_then_fade(
					ages[index], LIFE.impact_flash_hold_ms, LIFE.impact_flash_life_ms
				)
				var puff: float = _effects.puff_px.get(&"tank_cannon", EffectsLayer.PUFF_DEFAULT_PX)
				flashes.add_impact(LIFE, at, puff * LIFE.impact_flash_scale, alpha, seed_byte)
			seed_byte += 1
	var coded: Callable = func(item: CanvasItem) -> void: flashes.paint(item, _tex, _uv)
	var wide: float = step * ages.size() * (MUZZLE_WEAPONS.size() if muzzle else 1)
	_add_row(rows, row_name, label, Vector2(wide, 60.0), Callable(), coded)


## One row: `size` px of samples (at scale 1) on its ground line in the middle, at each zoom on
## each ground. `plain` paints sprites and lines into a `Stage`, `coded` the shader's quads into
## the `FxUber` item of that stage.
func _add_row(
	rows: VBoxContainer,
	row_name: String,
	label: String,
	size: Vector2,
	plain: Callable,
	coded: Callable = Callable()
) -> void:
	var tall: float = size.y * _top_zoom()
	var halves: Array[ColorRect] = _row(rows, "Row" + row_name, LABEL_PX + tall + ROW_GAP_PX)
	_label(halves[0], label, Vector2(GAP_PX, 0.0))
	var total: float = GAP_PX
	for zoom: float in ZOOMS:
		total += size.x * zoom + GROUP_GAP_PX
	for half: ColorRect in halves:
		half.custom_minimum_size.x = maxf(MIN_HALF_PX, total)
		var left: float = GAP_PX
		for zoom: float in ZOOMS:
			var stage: Stage = Stage.new()
			stage.name = "Z%03d" % roundi(zoom * 100.0)
			stage.position = Vector2(left, LABEL_PX + 0.5 * tall)
			stage.scale = Vector2(zoom, zoom)
			stage.plain = plain
			half.add_child(stage)
			if coded.is_valid():
				var item: FxUber = FxUber.attach(stage)
				item.painter = coded
				item.follow(SHADE_MS, false)
			left += size.x * zoom + GROUP_GAP_PX
