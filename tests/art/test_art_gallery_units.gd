extends GdUnitTestSuite
## The Units page of the art gallery (plan rows P101 and P102, ADR 0023): the six Derrick League
## units and the six Lumen Accord units as the generator draws them, a line for team A (the Signal
## triad) and one for team B (Kobolt) of each faction on each ground with the names under team B's
## line, the Derrick League's two lines above the Lumen Accord's two, and the Flarejack in the
## scene's zoom row at the camera zoom levels, sharp at each. The page keeps the effects atlas and
## the terrain patch (tests/art/test_art_assets.gd); the pages after it are in
## test_art_gallery_build.gd, test_art_gallery_pages.gd, test_art_gallery_icon_pages.gd,
## test_art_gallery_iso.gd and test_art_gallery_ground.gd. The squads play their walk and idle poses
## there too (plan row P139).

const Gallery: GDScript = preload("res://game/view/art_gallery.gd")
const Units: GDScript = preload("res://game/view/art_gallery_units.gd")
const GALLERY_PATH: String = "res://scenes/dev/art_gallery.tscn"
## The tightest 16:9 phone, a wider one and a 4:3 tablet (the sizes of test_art_assets.gd).
const BASES: Array[Vector2] = [Vector2(1280, 720), Vector2(1600, 720), Vector2(1280, 960)]
const IDS: Array[String] = [
	"rifle_squad", "rocket_squad", "light_tank", "heavy_tank", "artillery", "harvester"
]
const NAMES: Array[String] = [
	"Rig Hands", "Wildcatters", "Flarejack", "Bullhead", "Mortar Rig", "Tanker"
]
const ACCORD_IDS: Array[String] = [
	"renew_rifle", "renew_rocket", "renew_scout", "renew_tank", "renew_artillery", "renew_tanker"
]
const ACCORD_NAMES: Array[String] = [
	"Linemen", "Breakers", "Swift", "Torque", "Arcline", "Brine Runner"
]
## The four lines of a ground, top to bottom: the Derrick League's for team A and team B, then the
## Lumen Accord's (the names of a faction are under its team B line).
const ROWS: Array[String] = ["RosterA", "RosterB", "AccordA", "AccordB"]
const ARMED: Array[String] = [
	"light_tank", "heavy_tank", "artillery", "renew_scout", "renew_tank", "renew_artillery"
]
## The key triads of ADR 0023 section 5: team A's units carry the first, team B's the second.
const SIGNAL: Array[String] = ["#FF9446", "#E8681F", "#B04B12"]
const KOBOLT: Array[String] = ["#7AA2F7", "#3F6FE0", "#27479E"]
const TOLERANCE: float = 0.05  ## Summed difference of the three channels in 0 to 1.
const LEVELS: Array[float] = [0.75, 1.0, 1.5, 2.0]
## The squads that play poses, with the faction folder of their model.
const SQUADS: Array[Array] = [
	["rifle_squad", "fossil"],
	["rocket_squad", "fossil"],
	["renew_rifle", "renew"],
	["renew_rocket", "renew"],
]


## A gallery switches `SceneTree.quit_on_go_back` off while it is open and restores what it found,
## so galleries alive together restore it in the wrong order (see test_art_assets.gd).
func before_test() -> void:
	_assert_quit_on_go_back_restored()


func after() -> void:
	_assert_quit_on_go_back_restored()


func test_the_rosters_are_the_six_units_of_each_faction_by_their_names_in_role_order() -> void:
	assert_array(Gallery.ROSTER_IDS).is_equal(IDS)
	assert_array(Gallery.ROSTER_NAMES).is_equal(NAMES)
	assert_array(Gallery.ACCORD_IDS).is_equal(ACCORD_IDS)
	assert_array(Gallery.ACCORD_NAMES).is_equal(ACCORD_NAMES)
	for id: String in IDS:
		var model: ArtModel = load("res://assets/art/models/fossil/%s.tres" % id) as ArtModel
		assert_str(model.faction).is_equal("fossil")
		assert_bool(model.silhouette.begins_with(NAMES[IDS.find(id)] + ": ")).is_true()
	for id: String in ACCORD_IDS:
		var model: ArtModel = load("res://assets/art/models/renew/%s.tres" % id) as ArtModel
		assert_str(model.faction).is_equal("renew")
		(
			assert_bool(model.silhouette.begins_with(ACCORD_NAMES[ACCORD_IDS.find(id)] + ": "))
			. is_true()
		)
		# A column is one role: the Lumen Accord's unit under the Derrick League's has its category.
		var twin: ArtModel = load(
			"res://assets/art/models/fossil/%s.tres" % IDS[ACCORD_IDS.find(id)]
		)
		assert_str(model.category).override_failure_message(id).is_equal(twin.category)
		assert_array(model.parts()).override_failure_message(id).is_equal(twin.parts())


func test_each_ground_has_a_line_of_each_factions_six_units_for_team_a_and_one_for_team_b() -> void:
	var gallery: Control = await _open_gallery()
	for ground: String in ["Grass", "Sand"]:
		for row_name: String in ROWS:
			var is_a: bool = row_name.ends_with("A")
			var ids: Array[String] = ACCORD_IDS if row_name.begins_with("Accord") else IDS
			var shown: Array[String] = ACCORD_NAMES if row_name.begins_with("Accord") else NAMES
			var row: Node = gallery.get_node("%s/%s" % [ground, row_name])
			var path: String = "%s %s" % [ground, row_name]
			var rigs: Array[Node] = row.get_children().filter(
				func(node: Node) -> bool: return node is Node2D
			)
			assert_array(rigs.map(_node_name)).override_failure_message(path).is_equal(
				ids.map(func(id: String) -> String: return id.to_pascal_case())
			)
			var group: StringName = Gallery.TEAM_A_GROUP if is_a else Gallery.TEAM_B_GROUP
			for rig: Node2D in rigs:
				var id: String = String(rig.name).to_snake_case()
				var parts: Array[String] = ["Shadow", "Hull"]
				if ARMED.has(id):
					parts.append("Gun")
				(
					assert_array(rig.get_children().map(_node_name))
					. override_failure_message(path + " " + id)
					. is_equal(parts)
				)
				assert_bool(rig.is_in_group(group)).override_failure_message(path).is_true()
				assert_vector(rig.scale).is_equal(Vector2.ONE)
			var names: Array[String] = []
			for label: Node in row.find_children("Label*", "Label", false, false):
				names.append((label as Label).text)
			assert_array(names).override_failure_message(path).is_equal([] if is_a else shown)
		assert_bool(gallery.get_node(ground).has_node("SlotA")).is_false()


## The team colour is in the SVG text, replaced per player as the match-start bake does: a unit of
## team A holds the Signal colours and none of Kobolt, a unit of team B the other way round.
func test_team_a_is_drawn_in_the_signal_triad_and_team_b_in_kobolt() -> void:
	var gallery: Control = await _open_gallery()
	for ground: String in ["Grass", "Sand"]:
		for row_name: String in ROWS:
			var is_a: bool = row_name.ends_with("A")
			for rig: Node in gallery.get_node("%s/%s" % [ground, row_name]).get_children():
				if rig is Node2D:
					var images: Array[Image] = _team_images(rig as Node2D)
					var path: String = "%s %s %s" % [ground, row_name, rig.name]
					var own: int = _pixels_in(images, SIGNAL if is_a else KOBOLT)
					var other: int = _pixels_in(images, KOBOLT if is_a else SIGNAL)
					assert_int(own).override_failure_message(path).is_greater(0)
					# Signal's tones sit inside the fixed Ironward orange, so a redrawn Ironward
					# unit of team B cannot be free of them (ADR 0050 section 3).
					if is_a or not _has_fixed_orange(String(rig.name).to_snake_case()):
						assert_int(other).override_failure_message(path).is_equal(0)


## The zoom row is in the scene (tests/project pins its scales to the camera levels): the Flarejack
## at 0.75, 1 and 1.5, team A on grass and team B on sand, each drawn at the sharpness the zoom asks
## for (the texture holds one texel per screen px and the sprite is scaled back by the zoom).
func test_the_zoom_row_shows_the_flarejack_at_each_camera_zoom_in_its_grounds_team() -> void:
	var gallery: Control = await _open_gallery()
	var model: ArtModel = load("res://assets/art/models/fossil/light_tank.tres") as ArtModel
	var canvas: Vector2 = Vector2(ArtGen.layouts(model)[&"hull"].size)
	for ground: String in ["Grass", "Sand"]:
		var scales: Array[float] = []
		for node: Node in gallery.get_node(ground + "/ZoomRow").get_children():
			if not node is Node2D:
				continue
			var rig: Node2D = node as Node2D
			var zoom: float = rig.scale.x
			scales.append(zoom)
			assert_array(rig.get_children().map(_node_name)).is_equal(["Shadow", "Hull", "Gun"])
			var hull: Sprite2D = rig.get_node("Hull")
			assert_vector(hull.scale).is_equal_approx(Vector2.ONE / zoom, Vector2.ONE * 1e-6)
			assert_vector(Vector2(hull.texture.get_size())).is_equal_approx(
				canvas * 0.5 * zoom, Vector2.ONE * 1.0
			)
			var images: Array[Image] = _team_images(rig)
			var own: Array[String] = SIGNAL if ground == "Grass" else KOBOLT
			assert_int(_pixels_in(images, own)).override_failure_message(ground).is_greater(0)
			if ground == "Grass" or not _has_fixed_orange("light_tank"):
				var other: Array[String] = KOBOLT if ground == "Grass" else SIGNAL
				assert_int(_pixels_in(images, other)).is_equal(0)
		scales.sort()
		assert_array(scales).is_equal(LEVELS)


## A squad stands for a second, walks for 2.4 s (a frame every 0.1 s), stands again for a second,
## shows idle 0 for 1.3 s, stands for a second and shows idle 1 for 1.3 s (what the game will show,
## P142: an idle window, then the standing frame, then the other idle frame); the squad made next is
## 0.9 s further on in the script. The hull sprite shows the very frame of the model's walk or idle
## that the script asks for, in the squad's default view, on the canvas of that pose part.
func test_a_squad_plays_its_standing_frame_walk_and_idle_in_its_default_view() -> void:
	for spec: Array in SQUADS:
		var model: ArtModel = _squad_model(spec)
		var units: RefCounted = Units.new()
		var rig: Node2D = auto_free(units.make(String(model.art_id), 0))
		var hull: Sprite2D = rig.get_node("Hull")
		var layouts: Dictionary[StringName, ArtGen.Layout] = ArtGen.layouts(model)
		assert_array(hull.texture.get_image().get_data()).is_equal(
			_frame_data(model, &"hull", -1, 0)
		)
		# Seconds into the script, the part it shows and the frame of it.
		var script: Array[Array] = [
			[0.5, &"hull", -1],
			[1.55, &"walk", 1],
			[1.65, &"walk", 2],
			[2.55, &"walk", 3],
			[3.5, &"hull", -1],
			[4.7, &"idle", 0],
			[5.6, &"idle", 0],
			[6.0, &"hull", -1],
			[6.8, &"idle", 1],
			[7.9, &"idle", 1],
			[8.2, &"hull", -1],
		]
		var clock: float = 0.0
		for step: Array in script:
			units.advance(float(step[0]) - clock)
			clock = float(step[0])
			var part: StringName = step[1]
			var label: String = "%s %s f%d at %.2f s" % [model.art_id, part, step[2], clock]
			(
				assert_array(hull.texture.get_image().get_data())
				. override_failure_message(label)
				. is_equal(_frame_data(model, part, int(step[2]), 0))
			)
			var want: Vector2 = -Vector2(layouts[part].origin) * 0.5
			assert_vector(hull.offset).override_failure_message(label).is_equal_approx(
				want, Vector2.ONE * 0.01
			)
	# The squad writes its sprite when its frame changes and not on every advance.
	var steady: RefCounted = Units.new()
	var steady_rig: Node2D = auto_free(steady.make("rifle_squad", 0))
	var steady_hull: Sprite2D = steady_rig.get_node("Hull")
	steady.advance(1.55)  # Walk frame 1, which lasts until 1.6 s.
	steady_hull.offset = Vector2(999.0, 999.0)
	steady.advance(0.02)
	assert_vector(steady_hull.offset).is_equal(Vector2(999.0, 999.0))
	steady.advance(0.05)  # 1.62 s: walk frame 2.
	assert_bool(steady_hull.offset.x < 100.0).is_true()
	# The squad made second is 0.9 s on: at 0.25 s the first still stands, the second is 0.15 s
	# into its walk.
	var pair: RefCounted = Units.new()
	var first: Node2D = auto_free(pair.make("rifle_squad", 0))
	var second: Node2D = auto_free(pair.make("rocket_squad", 0))
	pair.advance(0.25)
	var first_model: ArtModel = _squad_model(SQUADS[0])
	var second_model: ArtModel = _squad_model(SQUADS[1])
	assert_array((first.get_node("Hull") as Sprite2D).texture.get_image().get_data()).is_equal(
		_frame_data(first_model, &"hull", -1, 0)
	)
	assert_array((second.get_node("Hull") as Sprite2D).texture.get_image().get_data()).is_equal(
		_frame_data(second_model, &"walk", 1, 0)
	)


## In the gallery the page's own `_process` plays the squads: the standing frame is what the page
## shows first, 1.55 s in it is the squad's walk frame 1, the rigs keep their Shadow and Hull and a
## tank is untouched.
func test_the_page_plays_the_squads_poses_and_leaves_the_other_units_alone() -> void:
	var gallery: Control = await _open_gallery()
	var squad: Sprite2D = gallery.get_node("Grass/RosterA/RifleSquad/Hull")
	var model: ArtModel = _squad_model(SQUADS[0])
	var tank: Sprite2D = gallery.get_node("Grass/RosterA/LightTank/Hull")
	var tank_data: PackedByteArray = tank.texture.get_image().get_data()
	# The page may have run a frame or two already: the script starts again from its first second.
	var units: RefCounted = gallery.get("_units")
	units.set("_clock", 0.0)
	units.call("advance", 0.0)
	assert_array(squad.texture.get_image().get_data()).is_equal(_frame_data(model, &"hull", -1, 0))
	gallery.call("_process", 1.55)  # The first squad is 0.55 s into its walk: its frame 1.
	assert_array(squad.texture.get_image().get_data()).is_equal(_frame_data(model, &"walk", 1, 0))
	assert_array(tank.texture.get_image().get_data()).is_equal(tank_data)
	for ground: String in ["Grass", "Sand"]:
		for row_name: String in ROWS:
			for rig: Node in gallery.get_node("%s/%s" % [ground, row_name]).get_children():
				if rig is Node2D:
					var parts: Array[String] = ["Shadow", "Hull"]
					if ARMED.has(String(rig.name).to_snake_case()):
						parts.append("Gun")
					assert_array(rig.get_children().map(_node_name)).is_equal(parts)


## A frame cannot turn (the view picks one of 16), and the gallery turns every sprite named
## `Turret`: the generated parts are not called that, so `_process` leaves them alone.
func test_generated_units_do_not_turn_with_the_gallery_turrets() -> void:
	var gallery: Control = await _open_gallery()
	gallery.call("_process", 0.5)
	for gun: Node in gallery.find_children("Gun", "Sprite2D", true, false):
		assert_float((gun as Sprite2D).rotation).is_equal(0.0)
	for row_name: String in ROWS:
		for rig: Node in gallery.get_node("Grass/" + row_name).get_children():
			if rig is Node2D:
				assert_float((rig as Node2D).rotation).is_equal(0.0)
	for turret: Node in gallery.find_children("Turret", "Sprite2D", true, false):
		var path: String = str(turret.get_path())
		for line: String in ["Roster", "Accord", "ZoomRow"]:
			assert_bool(path.contains(line)).override_failure_message(path).is_false()


## Every unit is inside its ground, clear of the two corner buttons, the effects atlas and the
## terrain patch, and no two units of a ground cover each other, whichever line they stand in or
## whether they stand in the zoom row; every name is inside its ground, is as narrow as its slot,
## and covers no unit of another line and no other name. On the phone that is tightest in height,
## a wider one and a tablet.
func test_the_roster_fits_each_half_and_keeps_clear_of_the_buttons_atlas_patch_and_zoom_row(
) -> void:
	for base: Vector2 in BASES:
		var gallery: Control = await _open_gallery(base)
		var problems: Array[String] = []
		var avoid: Array[Rect2] = [
			(gallery.get_node("%BackButton") as Control).get_global_rect(),
			(gallery.get_node("%PageButton") as Control).get_global_rect(),
			(gallery.get_node("TerrainRow/Frame") as Control).get_global_rect(),
		]
		for ground_name: String in ["Grass", "Sand"]:
			var ground: Control = gallery.get_node(ground_name)
			var half: Rect2 = ground.get_global_rect()
			var atlas: Rect2 = (ground.get_node("EffectsAtlas") as Control).get_global_rect()
			var seen: Dictionary[String, Rect2] = {}
			var names: Dictionary[String, Rect2] = {}
			for row_name: String in ROWS:
				var row: Node = ground.get_node(row_name)
				for rig: Node in row.get_children():
					if rig is Node2D:
						seen["%s %s" % [row_name, rig.name]] = _box(
							(rig as Node2D).get_node("Hull")
						)
					elif rig is Label:
						var label: Label = rig as Label
						names["%s %s" % [row_name, label.text]] = label.get_global_rect()
						assert_float(label.size.x).is_less_equal(Gallery.ROSTER_GAP_PX + 0.5)
			for node: Node in ground.get_node("ZoomRow").get_children():
				if node is Node2D:
					seen["ZoomRow " + node.name] = _box((node as Node2D).get_node("Hull"))
				elif node is Label:
					names["ZoomRow " + (node as Label).text] = (node as Label).get_global_rect()
			assert_int(seen.size()).is_equal(2 * (IDS.size() + ACCORD_IDS.size()) + LEVELS.size())
			# The zoom row's labels, one a level, are on the grass half only.
			var zoom_labels: int = LEVELS.size() if ground_name == "Grass" else 0
			var labels: int = IDS.size() + ACCORD_IDS.size() + zoom_labels
			assert_int(names.size()).is_equal(labels)
			for unit: String in seen:
				var box: Rect2 = seen[unit]
				if not half.encloses(box):
					problems.append("%s %s is outside its half" % [ground_name, unit])
				for other: Rect2 in avoid + [atlas]:
					if box.intersects(other):
						problems.append("%s %s is over %s" % [ground_name, unit, other])
				for other_unit: String in seen:
					if other_unit < unit and box.intersects(seen[other_unit]):
						problems.append("%s %s covers %s" % [ground_name, unit, other_unit])
			for text: String in names:
				var rect: Rect2 = names[text]
				if not half.encloses(rect):
					problems.append("%s name %s is outside its half" % [ground_name, text])
				for other_text: String in names:
					if other_text < text and rect.intersects(names[other_text]):
						problems.append("%s name %s covers %s" % [ground_name, text, other_text])
				for unit: String in seen:
					# A name sits under its own unit, which may reach into its box: only the units
					# of another line and the zoom row count.
					var same_line: bool = unit.split(" ")[0] == text.split(" ")[0]
					if not same_line and rect.intersects(seen[unit]):
						problems.append("%s name %s is over %s" % [ground_name, text, unit])
		assert_array(problems).override_failure_message(str(base)).is_empty()
		# One at a time: galleries alive together restore quit_on_go_back in a bad order.
		gallery.get_parent().free()


func _squad_model(spec: Array) -> ArtModel:
	return load("res://assets/art/models/%s/%s.tres" % [spec[1], spec[0]]) as ArtModel


## The raw pixels of frame `frame` of `part` of the model in its default view for team `triad`,
## rasterised as the gallery does (the key triad replaced by the player's, half size).
func _frame_data(model: ArtModel, part: StringName, frame: int, triad: int) -> PackedByteArray:
	var text: String = FileAccess.get_file_as_string(
		ArtGen.frame_path(model, part, model.default_dir(), frame)
	)
	var triads: Array[Array] = [SIGNAL, KOBOLT]
	for tone: int in 3:
		text = text.replace(ArtPalette.KEYS[model.faction][tone], triads[triad][tone])
	var image: Image = Image.new()
	image.load_svg_from_string(text, 0.5)
	return image.get_data()


## The images that can hold the team marker of a rig: its hull and, when it has one, its gun.
func _team_images(rig: Node2D) -> Array[Image]:
	var images: Array[Image] = [(rig.get_node("Hull") as Sprite2D).texture.get_image()]
	if rig.has_node("Gun"):
		images.append((rig.get_node("Gun") as Sprite2D).texture.get_image())
	return images


func _pixels_in(images: Array[Image], triad: Array[String]) -> int:
	var found: int = 0
	for image: Image in images:
		found += _pixels_of(image, triad)
	return found


## Whether the model of `id` has the fixed faction colour in panels (a detail of 1 or more).
func _has_fixed_orange(id: String) -> bool:
	for path: String in ArtGen.model_paths():
		if path.ends_with("/%s.tres" % id):
			return (load(path) as ArtModel).detail > 0
	return false


## The pixels of `image` that are within `TOLERANCE` of one of the three colours of a triad.
func _pixels_of(image: Image, triad: Array[String]) -> int:
	var keys: Array[Color] = []
	for hex: String in triad:
		keys.append(Color(hex))
	var found: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a < 0.95:
				continue
			for key: Color in keys:
				var gap: float = absf(pixel.r - key.r) + absf(pixel.g - key.g)
				if gap + absf(pixel.b - key.b) < TOLERANCE:
					found += 1
					break
	return found


## The bounding box of a sprite on screen.
func _box(sprite: Node) -> Rect2:
	var node: Sprite2D = sprite as Sprite2D
	return node.get_global_transform() * node.get_rect()


func _node_name(node: Node) -> String:
	return String(node.name)


func _assert_quit_on_go_back_restored() -> void:
	var restored: bool = get_tree().quit_on_go_back
	assert_bool(restored).override_failure_message("quit_on_go_back leaked").is_false()


## The gallery in a parent of `base_size`, the base size of a 16:9 phone unless given.
func _open_gallery(base_size: Vector2 = Vector2(1280, 720)) -> Control:
	var gallery: Control = auto_free((load(GALLERY_PATH) as PackedScene).instantiate())
	var parent: Control = auto_free(Control.new())
	parent.size = base_size
	add_child(parent)
	parent.add_child(gallery)
	await await_idle_frame()
	return gallery
