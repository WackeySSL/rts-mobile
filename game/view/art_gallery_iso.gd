extends Control
## The Iso page of the art gallery (plan row P99, ADR 0023 section 5): the generated blockouts of
## both factions, one type at a time (the two buttons step through them), every direction of the
## type at gameplay zoom in both team colours, and its default view at the camera zoom levels 0.75,
## 1 and 1.5. The grass half shows the frames in the Signal triad, the sand half in the Kobolt
## one; the rows repeat for the second triad under the first. A frame is the SVG text with the
## faction's key triad replaced by the player's (the match-start bake does the same, ADR 0023
## section 2) and rasterised at 0.5 x zoom; until the per-match atlas exists (P113) the page
## rasterises the frames itself. A turret or head sits at its mount (`ArtGen.mount_px`). Under
## every hull lies its cast shadow, every shadow below every hull (the game draws them in one layer
## at z 2); the default view of a unit at the three zooms also has its selection ellipse. The type's
## item card is left of the page button. A vehicle with a `damage` point also has the Damage rows
## under them (plan row P160, STYLE.md "Damage overlays"): its 16 directions at stage 1 (`Scar` of
## `scar1`) and at stage 2 (`Scar` of `scar2` and `Loose`), the neutral sheet's sprites at the
## model's `damage` and `hang` points, over the hull and under the turret. Built on first show;
## view-only. An aircraft with a `rotor` part (row 209) turns its blades over the blur disc at every
## hub at the full speed of `data/life_settings.tres`, and has a last row: its hull alone (no
## blades) at 32 px wide in grey, at 1x and 4x, the silhouette check of the art lens.

const FACTION_NAMES: Dictionary[StringName, String] = {&"fossil": "Ironward", &"renew": "Facet"}
## The players' triads (ADR 0023 section 5): player 1 Signal, player 2 Kobolt.
const TRIADS: Array[Array] = [
	["#FF9446", "#E8681F", "#B04B12"],
	["#7AA2F7", "#3F6FE0", "#27479E"],
]
const TRIAD_NAMES: Array[String] = ["Signal", "Kobolt"]
const BASE_SCALE: float = 0.5  ## 2x art at zoom 1: one tile is 64 px.
const ZOOMS: Array[float] = [0.75, 1.0, 1.5]  ## The camera zoom levels.
const HALF_WIDTH_PX: float = 640.0  ## One ground at the 16:9 base size.
const SLOT_GAP_PX: float = 8.0
const PER_LINE: int = 8  ## Directions: eight to a line, a wide frame may reach into its neighbour.
const LINE_GAP_PX: float = 12.0
const FIRST_TOP_PX: float = 160.0  ## Clear of the corner buttons, which cover 24 to 144 px.
const LABEL_PX: float = 26.0
const LABEL_FONT_PX: int = 20
const LABEL_COLOR: Color = Color("1C2127")
const BUTTON_PX: float = 120.0
const BUTTON_FONT_PX: int = 40
const TITLE_LEFT_PX: float = 432.0
const ICON_PX: float = 96.0  ## The item card, in the top right corner.
## The selection mark shown here (UF2): a diamond of this horizontal semi-axis, world px at zoom 1,
## with the ticks of the select sheet's middle arm, 1 dp a world px at every zoom of the page.
const RING_SEMI_PX: float = 27.0
const RING_FRAME: int = 2
const Z_SHADOW: int = 1  ## Shadows, then rings, then the hulls and what sits on them.
const Z_RING: int = 2
const Z_BODY: int = 3
## The minelayers also show their faction's mine marks (plan row P292, STYLE.md "The minelayers"):
## own and known enemy, in both triads, at zoom 0.75, 1 and 1.5. The marks' ground point.
const MINE_MARK_FACTION: Dictionary[StringName, StringName] = {
	&"fossil_shot_truck": &"fossil", &"renew_seeder": &"renew"
}
const MINE_MARK_STEP_PX: float = 104.0
const DAMAGE_STAGES: int = 2  ## The stages a vehicle is shown at.
## The loose part's scale on every vehicle (STYLE.md "Damage overlays"; the scar's is `scar_milli`):
## an alias of the view's one constant, `VehicleDamage.LOOSE_SCALE`.
const LOOSE_SCALE: float = VehicleDamage.LOOSE_SCALE
const BLADES_GROUP: StringName = &"gallery_rotor_blades"
const GREY_PX: float = 32.0  ## The silhouette check: the hull's canvas this wide.
const GREY_ZOOM: float = 4.0
const GREY_DIRS: int = 4  ## Directions in the check, spread round the turn.
const LIFE: LifeSettings = preload("res://data/life_settings.tres")

var grass_color: Color = Color("6F8F57")
var sand_color: Color = Color("CDB98F")
## A pre-rendered frame's team recolour (ADR 0053 section 4), as a match's `WorldSort` has it.
var recolour_pass: TeamRecolourPass = TeamRecolourPass.new()
var _paths: Array[String] = []
var _index: int = 0
var _title: Label = null
var _icon: TextureRect = null
var _content: Control = null
var _textures: Dictionary[String, ImageTexture] = {}
var _neutral: IsoSheetDef = null  ## The damage overlays' sheet, null while it is not there.


func _init() -> void:
	name = "IsoPage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_bottom = 1.0
	visible = false


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)


func _process(delta: float) -> void:
	if not visible:
		return
	var turn: float = TAU * LIFE.rotor_full_rev_s * delta
	for node: Node in get_tree().get_nodes_in_group(BLADES_GROUP):
		(node as Node2D).rotation += turn


## The list, the two buttons and the title, built when the page is first shown, so that a gallery
## that never turns to this page holds none of them.
func _build_ui() -> void:
	_paths = _model_paths()
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_content = Control.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	for step: int in [-1, 1]:
		var button: Button = Button.new()
		button.name = "Next" if step > 0 else "Previous"
		button.text = ">" if step > 0 else "<"
		button.position = Vector2(160.0 if step < 0 else 160.0 + BUTTON_PX + 16.0, 24.0)
		button.custom_minimum_size = Vector2(BUTTON_PX, BUTTON_PX)
		button.size = button.custom_minimum_size
		button.add_theme_font_size_override(&"font_size", BUTTON_FONT_PX)
		button.pressed.connect(_step.bind(step))
		add_child(button)
	_title = _label("", 560.0)
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.position = Vector2(TITLE_LEFT_PX + 24.0, 24.0 + BUTTON_PX / 2.0 - LABEL_PX / 2.0)
	add_child(_title)
	_icon = TextureRect.new()
	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.anchor_left = 1.0
	_icon.anchor_right = 1.0
	_icon.offset_right = -(24.0 + BUTTON_PX + 16.0)  # Left of the page button.
	_icon.offset_left = _icon.offset_right - ICON_PX
	_icon.offset_top = 24.0
	_icon.offset_bottom = 24.0 + ICON_PX
	add_child(_icon)


## The models the page steps through, in order: every one; a page built on this one may pick some.
func _model_paths() -> Array[String]:
	return ArtGen.model_paths()


func _on_visibility_changed() -> void:
	if not visible:
		return
	if _content == null:
		_build_ui()
		_fill()


func _step(step: int) -> void:
	_index = posmod(_index + step, _paths.size())
	_fill()


func _fill() -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_textures.clear()
	var model: ArtModel = load(_paths[_index]) as ArtModel
	_title.text = (
		"%d / %d  %s: %s (%s)"
		% [_index + 1, _paths.size(), FACTION_NAMES[model.faction], model.art_id, model.category]
	)
	_icon.texture = load(ArtGen.icon_path(model)) as Texture2D
	var layouts: Dictionary[StringName, ArtGen.Layout] = ArtGen.layouts(model)
	var box: Rect2 = _box(model, layouts)
	var grounds: Array[ColorRect] = [_ground("Grass", grass_color), _ground("Sand", sand_color)]
	var top: float = FIRST_TOP_PX
	for triad: int in TRIADS.size():
		var height: float = 0.0
		for ground: ColorRect in grounds:
			height = _section(ground, model, layouts, box, triad, top)
		top += height
	if _shows_damage(model):
		var damage_height: float = 0.0
		for ground: ColorRect in grounds:
			damage_height = _damage_section(ground, model, layouts, box, top)
		top += damage_height
	if model.pose_frames(&"walk") > 0:
		for triad: int in TRIADS.size():
			var poses_height: float = 0.0
			for ground: ColorRect in grounds:
				poses_height = _pose_section(ground, model, layouts, box, triad, top)
			top += poses_height
	if model.pose_frames(ArtModel.BRACE) > 0:  # An HQ vehicle's fold-out (P864).
		for triad: int in TRIADS.size():
			var brace_height: float = 0.0
			for ground: ColorRect in grounds:
				brace_height = _pose_section(
					ground, model, layouts, box, triad, top, [ArtModel.BRACE]
				)
			top += brace_height
	if layouts.has(ArtPrim.ROTOR):
		var grey_height: float = 0.0
		for ground: ColorRect in grounds:
			grey_height = _grey_section(ground, model, layouts, top)
		top += grey_height
	if MINE_MARK_FACTION.has(model.art_id):
		var marks_height: float = 0.0
		for ground: ColorRect in grounds:
			marks_height = _mine_marks(ground, MINE_MARK_FACTION[model.art_id], top)
		top += marks_height
	_content.custom_minimum_size = Vector2(0.0, maxf(top, get_viewport_rect().size.y))


## One triad on one ground: its label, a line per 8 directions at zoom 1 and the zoom row of the
## default view. Returns the height it took.
func _section(
	ground: ColorRect,
	model: ArtModel,
	layouts: Dictionary[StringName, ArtGen.Layout],
	box: Rect2,
	triad: int,
	top: float
) -> float:
	var row: Control = Control.new()
	row.name = TRIAD_NAMES[triad]
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.offset_top = top
	ground.add_child(row)
	var title: Label = _label(
		"%s, %s" % [TRIAD_NAMES[triad], "zoom 1, then 0.75 / 1 / 1.5"], HALF_WIDTH_PX
	)
	title.position.x = -HALF_WIDTH_PX / 2.0
	row.add_child(title)
	var rigs: Array[Node2D] = []
	var zooms: Array[float] = []
	var turning: StringName = &"head" if layouts.has(&"head") else &"hull"
	if model.category != &"bld" or layouts.has(&"head"):
		for dir: int in model.directions(turning):
			rigs.append(_rig(model, layouts, dir, triad, 1.0, "Dir%02d" % dir, false))
			zooms.append(1.0)
	var y: float = _flow(row, rigs, zooms, box, LABEL_PX, _slot_cap(box))
	rigs.clear()
	for zoom: float in ZOOMS:
		var rig_name: String = "Zoom%d" % roundi(zoom * 100.0)
		rigs.append(_rig(model, layouts, model.default_dir(), triad, zoom, rig_name, true))
	return _flow(row, rigs, ZOOMS, box, y, INF)


## The silhouette check of a rotor craft (row 209) on one ground: the hull alone, no blades, in
## `GREY_DIRS` directions at `GREY_PX` wide in grey, at 1x and at `GREY_ZOOM` x.
@warning_ignore("integer_division")
func _grey_section(
	ground: ColorRect, model: ArtModel, layouts: Dictionary[StringName, ArtGen.Layout], top: float
) -> float:
	var row: Control = Control.new()
	row.name = "Grey32"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.offset_top = top
	ground.add_child(row)
	var title: Label = _label("hull only, %d px, grey: 1x, then %dx" % [GREY_PX, GREY_ZOOM], 600.0)
	title.position.x = -300.0
	row.add_child(title)
	var layout: ArtGen.Layout = layouts[&"hull"]
	var scale_px: float = GREY_PX / float(layout.size.x)
	var dirs: Array[int] = model.directions(&"hull")
	var step: int = maxi(dirs.size() / GREY_DIRS, 1)
	var x: float = -HALF_WIDTH_PX / 2.0 + SLOT_GAP_PX
	var tall: float = 0.0
	for at: int in range(0, dirs.size(), step):
		var image: Image = Image.new()
		image.load_svg_from_string(
			FileAccess.get_file_as_string(ArtGen.frame_path(model, &"hull", dirs[at])), scale_px
		)
		image.convert(Image.FORMAT_LA8)
		image.convert(Image.FORMAT_RGBA8)
		var texture: ImageTexture = ImageTexture.create_from_image(image)
		for zoom: float in [1.0, GREY_ZOOM]:
			var shown: TextureRect = TextureRect.new()
			shown.texture = texture
			shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shown.size = Vector2(image.get_size()) * zoom
			shown.position = Vector2(x, LABEL_PX + (0.0 if zoom == 1.0 else GREY_PX))
			shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(shown)
			tall = maxf(tall, shown.position.y + shown.size.y)
		x += GREY_PX * GREY_ZOOM + SLOT_GAP_PX
	return tall + LINE_GAP_PX


## Whether the Damage rows are drawn: a vehicle with a `damage` point, once the neutral sheet is in.
func _shows_damage(model: ArtModel) -> bool:
	if _neutral == null:
		_neutral = IsoAtlas.load_neutral_sheet(IsoAtlas.NEUTRAL_SHEET)
	var kinds: Array[StringName] = []
	for emitter: Array in model.emitter_list():
		kinds.append(emitter[0])
	# An aircraft has no scar.
	return (
		_neutral != null and model.category == &"veh" and not model.flies() and kinds.has(&"damage")
	)


## The Damage rows of one ground: a line of 8 per 8 directions at zoom 1, for stage 1 and then
## stage 2, in the Signal triad. Returns the height it took.
func _damage_section(
	ground: ColorRect,
	model: ArtModel,
	layouts: Dictionary[StringName, ArtGen.Layout],
	box: Rect2,
	top: float
) -> float:
	var row: Control = Control.new()
	row.name = "Damage"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.offset_top = top
	ground.add_child(row)
	var title: Label = _label("Stage 1 (scar1), then stage 2 (scar2, loose)", HALF_WIDTH_PX)
	title.position.x = -HALF_WIDTH_PX / 2.0
	row.add_child(title)
	var y: float = LABEL_PX
	for stage: int in range(1, DAMAGE_STAGES + 1):
		var rigs: Array[Node2D] = []
		var zooms: Array[float] = []
		for dir: int in model.directions(&"hull"):
			rigs.append(
				_rig(model, layouts, dir, 0, 1.0, "Stage%dDir%02d" % [stage, dir], false, stage)
			)
			zooms.append(1.0)
		y = _flow(row, rigs, zooms, box, y, _slot_cap(box))
	return y


## The poses of a squad (plan row P280): its walk frames and then its idle frames in the default
## view at zoom 1, in one triad, each on its cast shadow, one line. Returns the height it took.
func _pose_section(
	ground: ColorRect,
	model: ArtModel,
	layouts: Dictionary[StringName, ArtGen.Layout],
	box: Rect2,
	triad: int,
	top: float,
	parts: Array[StringName] = [&"walk", &"idle"]
) -> float:
	var braced: bool = parts == [ArtModel.BRACE]
	var row: Control = Control.new()
	row.name = ("Brace" if braced else "Poses") + TRIAD_NAMES[triad]
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.offset_top = top
	ground.add_child(row)
	var title: Label = _label(
		(
			"%s, brace 0 to 2, in the deploy heading" % TRIAD_NAMES[triad]
			if braced
			else "%s, walk 0 to 3, then idle 0 and 1, in the default view" % TRIAD_NAMES[triad]
		),
		HALF_WIDTH_PX
	)
	title.position.x = -HALF_WIDTH_PX / 2.0
	row.add_child(title)
	var rigs: Array[Node2D] = []
	var zooms: Array[float] = []
	for part: StringName in parts:
		var dir: int = model.directions(part)[0] if braced else model.default_dir()
		for frame: int in model.pose_frames(part):
			var rig: Node2D = Node2D.new()
			rig.name = "%s%d" % [String(part).capitalize(), frame]
			rig.add_child(_sprite(model, ArtModel.SHADOW, dir, layouts[&"shadow"], triad, 1.0))
			rig.add_child(_sprite(model, part, dir, layouts[part], triad, 1.0, frame))
			rigs.append(rig)
			zooms.append(1.0)
	return _flow(row, rigs, zooms, box, LABEL_PX, _slot_cap(box))


## The faction's two mine marks in each triad: a row of the own mark at three zooms, then the
## known enemy mark at three zooms, a line per triad. Returns the height it took.
func _mine_marks(ground: ColorRect, faction: StringName, top: float) -> float:
	var row: Control = Control.new()
	row.name = "MineMarks"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.offset_top = top
	ground.add_child(row)
	var title: Label = _label("Mine marks: own, then known, at zoom 0.75 / 1 / 1.5", HALF_WIDTH_PX)
	title.position.x = -HALF_WIDTH_PX / 2.0
	row.add_child(title)
	var y: float = LABEL_PX
	for triad: int in TRIADS.size():
		var x: float = -HALF_WIDTH_PX / 2.0 + MINE_MARK_STEP_PX / 2.0
		for kind: String in MineMarkArt.KINDS:
			var art: IsoPlayerArt = IsoPlayerArt.make(
				faction,
				PackedStringArray(ArtPalette.KEYS[faction]),
				PackedStringArray(TRIADS[triad])
			)
			var text: String = art.recolour(MineMarkArt.text(faction, kind))
			for zoom: float in ZOOMS:
				var scale_px: float = BASE_SCALE * zoom
				var image: Image = Image.new()
				image.load_svg_from_string(text, scale_px)
				var sprite: Sprite2D = Sprite2D.new()
				sprite.name = (
					"%s%s%d" % [TRIAD_NAMES[triad], kind.capitalize(), roundi(zoom * 100.0)]
				)
				sprite.texture = ImageTexture.create_from_image(image)
				sprite.centered = false
				sprite.offset = -MineMarkArt.ORIGIN_PX * scale_px
				sprite.position = Vector2(x, y + MineMarkArt.ORIGIN_PX.y)
				row.add_child(sprite)
				x += MINE_MARK_STEP_PX
		y += MineMarkArt.ORIGIN_PX.y * 1.6 + LINE_GAP_PX
	return y


## The widest slot of a direction row that keeps eight to a line and the first and last rig, which
## reach past their slots, on the ground.
func _slot_cap(box: Rect2) -> float:
	var usable: float = (
		HALF_WIDTH_PX - 16.0 - (PER_LINE - 1) * SLOT_GAP_PX - box.size.x * BASE_SCALE
	)
	return usable / (PER_LINE - 1)


## Places the rigs left to right in lines no wider than a ground, each line centred, each rig's box
## centred in a slot of its width (at most `cap`); returns the `y` under the last line.
func _flow(
	row: Control, rigs: Array[Node2D], zooms: Array[float], box: Rect2, y: float, cap: float
) -> float:
	var lines: Array[PackedInt32Array] = []
	var widths: Array[float] = []
	var slots: Array[float] = []
	for i: int in rigs.size():
		slots.append(minf(box.size.x * BASE_SCALE * zooms[i], cap))
		var fits: bool = (
			not lines.is_empty()
			and widths[-1] + SLOT_GAP_PX + slots[i] <= HALF_WIDTH_PX - 16.0 + 0.5
		)
		if not fits:
			lines.append(PackedInt32Array())
			widths.append(-SLOT_GAP_PX)
		lines[-1].append(i)
		widths[-1] += SLOT_GAP_PX + slots[i]
	for n: int in lines.size():
		var x: float = -widths[n] / 2.0
		var up: float = 0.0
		var down: float = 0.0
		for k: int in lines[n]:
			up = maxf(up, -box.position.y * BASE_SCALE * zooms[k])
			down = maxf(down, box.end.y * BASE_SCALE * zooms[k])
		for k: int in lines[n]:
			var middle: float = x + slots[k] / 2.0 - box.get_center().x * BASE_SCALE * zooms[k]
			rigs[k].position = Vector2(middle, y + up)
			row.add_child(rigs[k])
			x += slots[k] + SLOT_GAP_PX
		y += up + down + LINE_GAP_PX
	return y


## A hull, its cast shadow and its turret or head, facing `dir` (a building has one view and only
## its head turns), standing on the rig's origin; a unit's ring too when `ringed`.
func _rig(
	model: ArtModel,
	layouts: Dictionary[StringName, ArtGen.Layout],
	dir: int,
	triad: int,
	zoom: float,
	rig_name: String,
	ringed: bool,
	stage: int = 0
) -> Node2D:
	var rig: Node2D = Node2D.new()
	rig.name = rig_name
	var hull_dir: int = -1 if model.category == &"bld" else dir
	rig.add_child(_sprite(model, ArtModel.SHADOW, hull_dir, layouts[&"shadow"], triad, zoom))
	if ringed and model.category != &"bld":
		rig.add_child(_ring(zoom))
	var hull: Sprite2D = _sprite(model, &"hull", hull_dir, layouts[&"hull"], triad, zoom)
	hull.position.y = -_lift_px(model) * zoom
	rig.add_child(hull)
	if stage > 0:
		_add_damage(rig, model, dir, zoom, stage)
	if layouts.has(ArtPrim.ROTOR):
		for hub: Vector3 in ArtRotor.hubs(model):
			var rotor: Node2D = Node2D.new()
			rotor.name = "Rotor"
			rotor.scale = RotorSpin.SQUASH
			rotor.position = hull.position + ArtGen.point_px(hub, dir) * BASE_SCALE * zoom
			var layout: ArtGen.Layout = layouts[ArtPrim.ROTOR]
			rotor.add_child(_sprite(model, ArtPrim.ROTOR, -1, layout, triad, zoom, ArtRotor.BLUR))
			var blades: Sprite2D = _sprite(
				model, ArtPrim.ROTOR, -1, layout, triad, zoom, ArtRotor.BLADES
			)
			blades.rotation = RotorSpin.PLAN_TURN + dir * 0.4
			blades.add_to_group(BLADES_GROUP)
			rotor.add_child(blades)
			rig.add_child(rotor)
	for part: StringName in [&"turret", &"head"]:
		if layouts.has(part):
			var top: Sprite2D = _sprite(model, part, dir, layouts[part], triad, zoom)
			top.position = ArtGen.mount_px(model, 6 if model.category == &"bld" else dir)
			top.position *= BASE_SCALE * zoom
			rig.add_child(top)
	return rig


## How far an aircraft's hull hovers above its shadow, world px at zoom 1; 0 for a ground model.
func _lift_px(model: ArtModel) -> float:
	return float(maxi(model.fly_px, model.low_fly_px))


## The overlays of damage `stage` on a vehicle's rig (`Scar`, and at stage 2 `Loose`), in the order
## of the tree after the hull: the scar at the `damage` point scaled by `scar_milli`, the loose part
## at the `hang` point (on the camera side but in d00 and d08), at `LOOSE_SCALE` and mirrored when
## that is left of the centre.
## A look is a frame of the part, alternating with the direction.
func _add_damage(rig: Node2D, model: ArtModel, dir: int, zoom: float, stage: int) -> void:
	var scale_px: float = BASE_SCALE * zoom
	for emitter: Array in model.emitter_list():
		if emitter[0] == &"damage":
			var part: StringName = &"scar1" if stage == 1 else &"scar2"
			var scar: Sprite2D = _overlay(part, dir % 2, false, zoom)
			scar.name = "Scar"
			scar.position = ArtGen.point_px(emitter[1], dir) * scale_px
			scar.scale = Vector2.ONE * model.scar_milli / 1000.0
			rig.add_child(scar)
		elif emitter[0] == &"hang" and stage == DAMAGE_STAGES:
			var at: Vector2 = ArtGen.hang_point_px(emitter[1], dir)
			var look: int = dir % 2 + (0 if model.marks == &"tracks" else 2)
			var loose: Sprite2D = _overlay(&"loose", look, at.x < 0.0, zoom)
			loose.name = "Loose"
			loose.position = at * scale_px
			loose.scale = Vector2.ONE * LOOSE_SCALE
			rig.add_child(loose)


## A frame of the neutral sheet drawn with its anchor at the sprite's position, `flip` mirrors it
## across the anchor.
func _overlay(part: StringName, frame: int, flip: bool, zoom: float) -> Sprite2D:
	var scale_px: float = BASE_SCALE * zoom
	var path: String = _neutral.path(part, -1, frame)
	var key: String = "%s %s" % [path, zoom]
	if not _textures.has(key):
		var image: Image = Image.new()
		image.load_svg_from_string(FileAccess.get_file_as_string(path), scale_px)
		_textures[key] = ImageTexture.create_from_image(image)
	var anchor: Vector2 = Vector2(_neutral.anchor(part))
	var size: Vector2 = Vector2(_neutral.frame_size(part))
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = _textures[key]
	sprite.centered = false
	sprite.flip_h = flip
	sprite.offset = -Vector2(size.x - anchor.x if flip else anchor.x, anchor.y) * scale_px
	sprite.z_index = Z_BODY
	return sprite


func _sprite(
	model: ArtModel,
	part: StringName,
	dir: int,
	layout: ArtGen.Layout,
	triad: int,
	zoom: float,
	frame: int = -1
) -> Sprite2D:
	var scale_px: float = BASE_SCALE * zoom
	var path: String = ArtGen.frame_path(model, part, dir, frame)
	var key: String = "%s %d %d %s" % [path, dir, triad, zoom]
	if not _textures.has(key):
		var image: Image = Image.new()
		if path.ends_with(".png"):
			image = _png_frame(path, Vector2(layout.size) * scale_px, triad)
		else:
			var text: String = FileAccess.get_file_as_string(path)
			for tone: int in 3:
				text = text.replace(ArtPalette.KEYS[model.faction][tone], TRIADS[triad][tone])
			image.load_svg_from_string(text, scale_px)
		_textures[key] = ImageTexture.create_from_image(image)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = String(part).capitalize()
	sprite.texture = _textures[key]
	sprite.centered = false
	sprite.offset = -Vector2(layout.origin) * scale_px
	sprite.z_index = Z_SHADOW if part == ArtModel.SHADOW else Z_BODY
	return sprite


## A pre-rendered frame (ADR 0053) in triad `triad`'s mid, resized to `size` px with Lanczos.
func _png_frame(path: String, size: Vector2, triad: int) -> Image:
	var image: Image = IsoAtlas.read_png(path)
	if image == null:
		return Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	image = recolour_pass.recolour(image, Color(TRIADS[triad][1]))
	image.resize(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)), Image.INTERPOLATE_LANCZOS)
	return image


## The selection ellipse on the ground round the rig's origin: its horizontal semi-axis is the
## radius x 32 x sqrt 2 px at zoom 1 (ADR 0023 section 1), the texture's 72 px at scale 1.
func _ring(zoom: float) -> Node2D:
	var ring: Node2D = Node2D.new()
	ring.name = "Ring"
	ring.z_index = Z_RING
	var sheet: IsoSheetDef = IsoAtlas.load_neutral_sheet(IsoAtlas.MARK_SHEET)
	if sheet == null:
		return ring
	for corner: int in RingSize.CORNER_AT.size():
		var part: StringName = RingSize.CORNER_PART[corner]
		var path: String = sheet.path(part, -1, RING_FRAME)
		if not _textures.has(path):
			var image: Image = Image.new()
			image.load_svg_from_string(FileAccess.get_file_as_string(path), BASE_SCALE)
			_textures[path] = ImageTexture.create_from_image(image)
		var tick: Sprite2D = Sprite2D.new()
		tick.texture = _textures[path]
		tick.centered = false
		tick.offset = -Vector2(sheet.anchor(part)) * BASE_SCALE
		tick.scale = RingSize.CORNER_FLIP[corner]
		tick.position = RingSize.CORNER_AT[corner] * RING_SEMI_PX * zoom
		ring.add_child(tick)
	return ring


## Everything a rig of the model can cover, in 2x px from its ground point.
func _box(model: ArtModel, layouts: Dictionary[StringName, ArtGen.Layout]) -> Rect2:
	var hull: ArtGen.Layout = layouts[&"hull"]
	var shadow: ArtGen.Layout = layouts[&"shadow"]
	var box: Rect2 = Rect2(-Vector2(hull.origin), Vector2(hull.size))
	# An aircraft's hull hovers `fly_px` above its ground point (P245).
	box.position.y -= _lift_px(model) / BASE_SCALE
	box = box.merge(Rect2(-Vector2(shadow.origin), Vector2(shadow.size)))
	for part: StringName in [&"turret", &"head"]:
		if layouts.has(part):
			for dir: int in model.directions(part):
				var layout: ArtGen.Layout = layouts[part]
				var at: Vector2 = ArtGen.mount_px(model, 6 if model.category == &"bld" else dir)
				box = box.merge(Rect2(at - Vector2(layout.origin), Vector2(layout.size)))
	return box


func _ground(ground_name: String, color: Color) -> ColorRect:
	var is_grass: bool = ground_name == "Grass"
	var ground: ColorRect = ColorRect.new()
	ground.name = ground_name
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.color = color
	ground.anchor_left = 0.0 if is_grass else 0.5
	ground.anchor_right = 0.5 if is_grass else 1.0
	ground.anchor_bottom = 1.0
	_content.add_child(ground)
	return ground


func _label(text: String, width: float) -> Label:
	var label: Label = Label.new()
	label.name = "Label"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", LABEL_FONT_PX)
	label.add_theme_color_override(&"font_color", LABEL_COLOR)
	label.size = Vector2(width, LABEL_PX)
	return label
