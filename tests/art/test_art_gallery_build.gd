extends GdUnitTestSuite
## The Build page of the art gallery (plan rows P103 and P104, ADR 0023 sections 2 and 5): one
## building at a time on the iso ground with a tank of its faction in front of it and one behind
## it, at the camera zoom levels 1, 0.75 and 1.5 in the two triads, grass on the left and sand on
## the right. The frames are the atlas `IsoAtlas` bakes for the two players (the shadows on its
## second page), the rigs hang under one y-sorted node, the cast shadows lie under every body, and
## a defence's head faces the tank in front of it, for the Derrick League's eight buildings and the
## Lumen Accord's. The buildings
## themselves are pinned in test_fossil_buildings.gd and test_renew_buildings.gd.

const GALLERY_PATH: String = "res://scenes/dev/art_gallery.tscn"
const BUILD_PAGE: int = 1
const BASES: Array[Vector2] = [Vector2(1280, 720), Vector2(1600, 720), Vector2(1280, 960)]
const SECTIONS: Array[String] = [
	"Zoom100Signal",
	"Zoom100Kobolt",
	"Zoom75Signal",
	"Zoom75Kobolt",
	"Zoom150Signal",
	"Zoom150Kobolt"
]
const ZOOM_OF: Dictionary[String, float] = {"Zoom100": 1.0, "Zoom75": 0.75, "Zoom150": 1.5}
const TRIAD_OF: Dictionary[String, int] = {"Signal": 0, "Kobolt": 1}
const SIGNAL_MID: String = "E8681F"
const KOBOLT_MID: String = "3F6FE0"
const IRONWARD_ORANGE: String = "FF6E1F"  ## The faction's fixed colour, the emblem's tint.
const FACET_BLUE: String = "40A3FF"
const ART_SCALE: float = 0.5
## Buildings of both factions the scene is checked on, each with the tank of its faction, and the
## two that carry a head.
const SCENES: Array[Array] = [
	["barracks", "heavy_tank"],
	["defence_turret", "heavy_tank"],
	["headquarters", "heavy_tank"],
	["renew_barracks", "renew_tank"],
	["renew_defence", "renew_tank"],
	["renew_hq", "renew_tank"],
]
const ARMED: Array[String] = ["defence_turret", "renew_defence", "fossil_aa", "renew_aa"]
## The buildings with an `anim` part (P143).
const ANIMATED: Array[String] = [
	"fossil_space",
	"renew_space",
	"fossil_radar",
	"fossil_strike",
	"power_plant",
	"renew_barracks",
	"renew_hq",
	"renew_power",
	"renew_radar",
	"renew_strike",
]


## A gallery switches `SceneTree.quit_on_go_back` off while it is open and restores what it found,
## so galleries alive together restore it in the wrong order (see test_art_assets.gd).
func before_test() -> void:
	_assert_quit_on_go_back_restored()


func after() -> void:
	_assert_quit_on_go_back_restored()


## The gallery restores what it found, not a fixed value: a true put there is true again after it.
func test_the_gallery_puts_back_the_quit_setting_it_found() -> void:
	get_tree().quit_on_go_back = true
	var gallery: Control = await _open_gallery()
	assert_bool(get_tree().quit_on_go_back).is_false()
	gallery.get_parent().remove_child(gallery)
	assert_bool(get_tree().quit_on_go_back).is_true()
	get_tree().quit_on_go_back = false


func test_the_page_steps_through_every_building_of_both_factions_with_two_big_buttons() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	var total: int = _building_paths().size()
	assert_int(total).is_greater_equal(16)
	assert_str((page.get_node("Title") as Label).text).contains("1 / %d" % total)
	var first: String = (page.get_node("Title") as Label).text
	for button_name: String in ["Previous", "Next"]:
		var button: Button = page.get_node(button_name)
		assert_vector(button.size).is_greater_equal(Vector2(120, 120))
		assert_bool(button.get_global_rect().intersects(_corner_buttons(gallery)[0])).is_false()
		assert_bool(button.get_global_rect().intersects(_corner_buttons(gallery)[1])).is_false()
	page.get_node("Next").pressed.emit()
	assert_str((page.get_node("Title") as Label).text).contains("2 / %d" % total)
	page.get_node("Previous").pressed.emit()
	assert_str((page.get_node("Title") as Label).text).is_equal(first)
	page.get_node("Previous").pressed.emit()
	assert_str((page.get_node("Title") as Label).text).contains("%d / %d" % [total, total])
	# The faction's emblem, tinted in its key colour, beside the item card, where the file exists.
	var scroll: ScrollContainer = page.get_node("Scroll")
	assert_int(scroll.horizontal_scroll_mode).is_equal(ScrollContainer.SCROLL_MODE_DISABLED)
	assert_int(scroll.mouse_filter).is_not_equal(Control.MOUSE_FILTER_IGNORE)
	await _show(page, "barracks")
	var emblem: TextureRect = page.get_node("Emblem")
	assert_str(emblem.texture.resource_path).ends_with("icons/emblem_fossil.svg")
	assert_that(emblem.modulate).is_equal(Color(IRONWARD_ORANGE))
	assert_str((page.get_node("Icon") as TextureRect).texture.resource_path).ends_with(
		"item_barracks.png"  # Pre-rendered since P646a.
	)
	# The Lumen Accord's building shows the Lumen Accord's emblem, tinted in the fixed Facet blue.
	await _show(page, "renew_barracks")
	assert_str(emblem.texture.resource_path).ends_with("icons/emblem_renew.svg")
	assert_that(emblem.modulate).is_equal(Color(FACET_BLUE))
	assert_str((page.get_node("Icon") as TextureRect).texture.resource_path).ends_with(
		"item_renew_barracks.png"  # Pre-rendered since P647a.
	)


func test_a_building_is_shown_at_three_zooms_in_two_triads_on_grass_and_sand() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	for id: String in _building_ids():
		await _show(page, id)
		for ground: String in ["Grass", "Sand"]:
			var rows: Node = page.get_node("Scroll/Content/" + ground)
			assert_array(rows.get_children().map(_node_name)).override_failure_message(id).is_equal(
				SECTIONS
			)
			for section: Node in rows.get_children():
				assert_str((section.get_child(0) as Label).text).is_equal(
					"%s, zoom %s" % [_triad_name(section), _zoom(section)]
				)
				assert_array(section.get_node("Scene").get_children().map(_node_name)).is_equal(
					["Ground", "Rigs"]
				)
		# Six sections tall: a list to drag, with room to scroll on the tightest phone.
		assert_float((page.get_node("Scroll/Content") as Control).custom_minimum_size.y).is_greater(
			720.0
		)


## The scene is what a match draws: the diamonds of the ground under a y-sorted node of three rigs,
## each Shadow (under every body), Hull and, for the tank, the Turret or, for the defence, the Head
## at its mount, all regions of the one atlas at `0.5 / bake_scale` times the zoom. The same for a
## building of the Derrick League with its Bullhead and one of the Lumen Accord's with its tank.
func test_the_scene_is_a_sorted_world_of_one_building_and_two_tanks_on_iso_ground() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	var checked: int = 0
	for pair: Array in SCENES:
		var id: String = pair[0]
		await _show(page, id)
		var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
		var sheet: IsoSheetDef = index.sheet(StringName(id))
		var tank: IsoSheetDef = index.sheet(StringName(pair[1]))
		var n: int = sheet.footprint
		for ground: String in ["Grass", "Sand"]:
			for section: Node in page.get_node("Scroll/Content/" + ground).get_children():
				var zoom: float = _zoom(section)
				var triad: int = TRIAD_OF[_triad_name(section)]
				var scene: Node2D = section.get_node("Scene")
				var floor_tiles: Node2D = scene.get_node("Ground")
				assert_int(floor_tiles.z_index).is_equal(-2)
				assert_int(floor_tiles.get_child_count()).is_equal((n + 2) * (n + 2))
				for tile: Sprite2D in floor_tiles.get_children():
					var cell: PackedStringArray = tile.name.trim_prefix("Cell").split("_")
					var variant: String = "ab"[(int(cell[0]) + int(cell[1])) & 1]
					var want: String = "%s_%s.svg" % [ground.to_lower(), variant]
					assert_str(tile.texture.resource_path).override_failure_message(id).ends_with(
						"ground/" + want
					)
					assert_vector(tile.scale).is_equal(Vector2.ONE * zoom)
				var rigs: Node2D = scene.get_node("Rigs")
				assert_bool(rigs.y_sort_enabled).is_true()
				assert_array(rigs.get_children().map(_node_name)).is_equal(
					["Building", "Front", "Behind"]
				)
				var building: Node2D = rigs.get_node("Building")
				var front: Node2D = rigs.get_node("Front")
				var behind: Node2D = rigs.get_node("Behind")
				assert_vector(building.position).is_equal(Vector2.ZERO)
				# In front means south of the building's centre on the screen, behind north of it
				# (the sort key of `WorldSort`), and the tank in front stands clear of the footprint.
				assert_float(front.position.y).is_greater(building.position.y)
				assert_float(behind.position.y).is_less(building.position.y)
				assert_vector(front.position).is_equal_approx(
					IsoProjection.ground_to_px(n * 500 + 700, n * 500 + 700) * zoom,
					Vector2(0.01, 0.01)
				)
				assert_float(front.position.y).is_greater(16.0 * n * zoom)
				assert_float(behind.position.y).is_less(-16.0 * n * zoom)
				var parts: Array = ["Shadow", "Hull"]
				if sheet.has_part(&"anim"):
					parts.append("Anim")
				if id in ARMED:
					parts.append("Head")
				assert_array(building.get_children().map(_node_name)).is_equal(parts)
				for unit: Node2D in [front, behind]:
					assert_array(unit.get_children().map(_node_name)).is_equal(
						["Shadow", "Hull", "Turret"]
					)
				_check_rig(page, building, sheet, -1, zoom, triad)
				# The units face their faction's default view: d06 for the Derrick League's Bullhead,
				# d10 for the Lumen Accord's tank.
				var heading: int = 6 if tank.faction == &"fossil" else 10
				_check_rig(page, front, tank, heading, zoom, triad)
				_check_rig(page, behind, tank, heading, zoom, triad)
				checked += 1
	assert_int(checked).is_equal(SCENES.size() * 2 * SECTIONS.size())


## A building with an `anim` part (plan row P143) has an `Anim` sprite after its `Hull` that plays
## the part's frames on the page's clock: frame 0 when the page is built, the frame of the elapsed
## time after `_process`, wrapping at the last, written only when the frame changes.
func test_an_animated_building_plays_its_anim_frames_on_the_pages_clock() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	var played: int = 0
	for id: String in ANIMATED:
		await _show(page, id)
		var sheet: IsoSheetDef = index.sheet(StringName(id))
		var anims: Array[Node] = page.find_children("Anim", "Sprite2D", true, false)
		assert_int(anims.size()).override_failure_message(id).is_equal(2 * SECTIONS.size())
		var frames: int = sheet.frame_count(&"anim")
		var frame_s: float = sheet.anim_ms / 1000.0
		# Built at frame 0 in every section, in its own triad.
		for anim: Sprite2D in anims:
			var triad: int = TRIAD_OF[_triad_name(anim.get_node("../../../.."))]
			var want: Rect2i = page.atlas.region(sheet.art_id, &"anim", -1, triad, 0)
			assert_bool(want.has_area()).override_failure_message(id).is_true()
			assert_that(anim.region_rect).override_failure_message(id).is_equal(Rect2(want))
			assert_int(anim.z_index).is_equal(0)
			var hull: Node = anim.get_parent().get_node("Hull")
			assert_int(anim.get_index()).is_equal(hull.get_index() + 1)
		var clock: float = page._clock_ms / 1000.0
		for step: int in [1, 2, frames - 1, frames, frames + 1]:
			# Move the clock to the middle of frame `step` counted from where it stands.
			var base: float = floorf(clock / (frames * frame_s)) * frames * frame_s
			var target: float = base + (step + 0.5) * frame_s
			page._process(target - clock)
			clock = target
			var shown: int = step % frames
			for anim: Sprite2D in anims:
				var triad: int = TRIAD_OF[_triad_name(anim.get_node("../../../.."))]
				var want: Rect2i = page.atlas.region(sheet.art_id, &"anim", -1, triad, shown)
				(
					assert_that(anim.region_rect)
					. override_failure_message("%s step %d frame %d" % [id, step, shown])
					. is_equal(Rect2(want))
				)
			played += 1
		# A tick inside the same frame writes nothing: a sentinel region stays until the frame
		# changes, and then the frame's region replaces it.
		var sentinel: Rect2 = Rect2(1, 2, 3, 4)
		for anim: Sprite2D in anims:
			anim.region_rect = sentinel
		page._process(frame_s * 0.1)
		for anim: Sprite2D in anims:
			assert_that(anim.region_rect).override_failure_message(id).is_equal(sentinel)
		page._process(frame_s)
		for anim: Sprite2D in anims:
			assert_that(anim.region_rect).override_failure_message(id).is_not_equal(sentinel)
		# The scene's bounds hold the `anim` canvas, which can reach past the body's.
		var tank: IsoSheetDef = index.sheet(
			&"renew_tank" if sheet.faction == &"renew" else &"heavy_tank"
		)
		var bounds: Rect2 = page._scene_bounds(sheet, tank, 1.0)
		var canvas: Rect2 = page._frame_rect(sheet, &"anim", Vector2.ZERO, 1.0)
		(
			assert_bool(canvas.has_area() and bounds.encloses(canvas))
			. override_failure_message(id)
			. is_true()
		)
	assert_int(played).is_equal(ANIMATED.size() * 5)
	# A building without an `anim` part has no `Anim` sprite and the page plays nothing for it.
	await _show(page, "barracks")
	assert_int(page.find_children("Anim", "Sprite2D", true, false).size()).is_equal(0)


## The Stage button (P158a, ADR 0029): intact, SKADET, KRITISK. A building that has the patches
## draws the body from its cut row down and the stage's patch over it, `Damage` right after `Hull`
## at the body's position, in every section and in the triad's own colours, sized per part from the
## texels it really has (the patch is baked at `IsoAtlas.DAMAGE_SCALE`); the `Anim` runs at
## SKADET and at KRITISK where the sheet says so; a defence's `Head` stays; the tanks stay as they
## are; the third press is the intact page again. A building without patches shows no patch.
func test_the_stage_button_shows_each_building_at_its_damage_stages() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	var index: IsoIndex = load(IsoIndex.PATH) as IsoIndex
	var button: Button = page.get_node("Stage")
	assert_vector(button.size).is_greater_equal(Vector2(48, 48))
	assert_bool(button.get_global_rect().intersects(_corner_buttons(gallery)[0])).is_false()
	assert_bool(button.get_global_rect().intersects(_corner_buttons(gallery)[1])).is_false()
	assert_str(button.text).is_equal(page.STAGE_NAMES[0])
	var staged: int = 0
	for id: String in _building_ids():
		var sheet: IsoSheetDef = index.sheet(StringName(id))
		# A sheet with a KRITISK patch only (ADR 0034: the space centres) is staged too.
		if BuildingDamage.picture(sheet, 2) == 0:
			page.get_node("Next").pressed.emit()
			continue
		staged += 1
		assert_int(sheet.cuts.size()).override_failure_message(id).is_equal(2)
		assert_int(page.find_children("Damage", "Sprite2D", true, false).size()).is_equal(0)
		for stage: int in [1, 2]:
			button.pressed.emit()
			assert_str(button.text).is_equal(page.STAGE_NAMES[stage])
			var picture: int = BuildingDamage.picture(sheet, stage)
			var patches: Array[Node] = page.find_children("Damage", "Sprite2D", true, false)
			# SKADET shows the intact picture: no patch.
			assert_int(patches.size()).override_failure_message(id).is_equal(
				2 * SECTIONS.size() if picture > 0 else 0
			)
			# The `Anim` child runs at SKADET and at KRITISK only where the sheet says so.
			var anims: int = page.find_children("Anim", "Sprite2D", true, false).size()
			var runs: bool = sheet.has_part(&"anim") and (picture != 2 or sheet.anim_kritisk)
			assert_int(anims).override_failure_message("%s stage %d" % [id, stage]).is_equal(
				2 * SECTIONS.size() if runs else 0
			)
			if id in ARMED:
				_check_heads(page, sheet, stage)
			for patch: Sprite2D in patches:
				_check_patch(page, patch, sheet, picture)
		button.pressed.emit()  # Intact again.
		assert_str(button.text).is_equal(page.STAGE_NAMES[0])
		assert_int(page.find_children("Damage", "Sprite2D", true, false).size()).is_equal(0)
		page.get_node("Next").pressed.emit()
	assert_int(staged).is_equal(26)  # Eight, space centres, anti-air, airfields, engineering, repair.


## The body of a stage is trimmed at the integer ceil of the cut in texels, with the clip on, also
## where the raster is not the canvas (a body baked below the bake scale): a floor would leave
## a row that the patch does not cover.
func test_the_body_is_trimmed_at_the_integer_ceil_of_the_cut_in_texels() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	var sprite: Sprite2D = auto_free(Sprite2D.new())
	sprite.region_rect = Rect2(10, 20, 100, 150)  # A raster of 150 rows for a canvas of 200.
	sprite.offset = Vector2(-5, -7)
	page._trim_to_cut(sprite, 89, 200)  # 89 * 150 / 200 = 66.75: row 67, not 66.
	assert_that(sprite.region_rect).is_equal(Rect2(10, 87, 100, 83))
	assert_that(sprite.offset).is_equal(Vector2(-5, 60))
	assert_bool(sprite.region_filter_clip_enabled).is_true()
	sprite.region_rect = Rect2(0, 0, 100, 150)
	sprite.offset = Vector2.ZERO
	page._trim_to_cut(sprite, 80, 200)  # 80 * 150 / 200 = 60 exactly: no extra row.
	assert_that(sprite.region_rect).is_equal(Rect2(0, 60, 100, 90))
	assert_that(sprite.offset).is_equal(Vector2(0, 60))
	sprite.region_rect = Rect2(0, 0, 100, 200)  # The raster is the canvas: the cut itself.
	sprite.offset = Vector2.ZERO
	page._trim_to_cut(sprite, 89, 200)
	assert_that(sprite.region_rect).is_equal(Rect2(0, 89, 100, 111))


## A `Damage` sprite of `stage`: its region, its place right after its `Hull` at the body's
## position, the trimmed body under it and the sizes that come from the texels each part really has.
func _check_patch(page: Control, patch: Sprite2D, sheet: IsoSheetDef, stage: int) -> void:
	var id: String = String(sheet.art_id)
	var triad: int = TRIAD_OF[_triad_name(patch.get_node("../../../.."))]
	var part: StringName = StringName("dmg%d" % stage)
	var want: Rect2i = page.atlas.region(sheet.art_id, part, -1, triad)
	assert_bool(want.has_area()).override_failure_message(id).is_true()
	assert_that(patch.region_rect).override_failure_message(id).is_equal(Rect2(want))
	var hull: Sprite2D = patch.get_parent().get_node("Hull")
	assert_int(patch.get_index()).is_equal(hull.get_index() + 1)
	assert_vector(patch.position).override_failure_message(id).is_equal(hull.position)
	assert_bool(patch.centered).is_false()
	assert_int(patch.z_index).is_equal(hull.z_index)
	var whole: Rect2i = page.atlas.region(sheet.art_id, &"hull", -1, triad)
	var rows: int = IsoAtlas.body_cut_row(
		sheet.cuts[stage - 1], sheet.frame_size(&"hull").y, whole.size.y
	)
	assert_that(hull.region_rect).override_failure_message(id).is_equal(
		Rect2(whole.position.x, whole.position.y + rows, whole.size.x, whole.size.y - rows)
	)
	assert_bool(hull.region_filter_clip_enabled).is_true()
	var per_hull: Vector2 = IsoAtlas.texels_per_px(
		sheet.frame_size(&"hull"), page.atlas.part_scale(&"hull")
	)
	var per_patch: Vector2 = IsoAtlas.texels_per_px(
		sheet.frame_size(part), page.atlas.part_scale(part)
	)
	assert_vector(per_patch).is_not_equal(per_hull)
	assert_vector(hull.offset).is_equal_approx(
		Vector2(-sheet.origin(&"hull")) * per_hull + Vector2(0.0, rows), Vector2.ONE * 0.01
	)
	assert_vector(patch.offset).is_equal_approx(
		Vector2(-sheet.origin(part)) * per_patch, Vector2.ONE * 0.01
	)
	var zoom: float = _zoom(patch.get_node("../../../.."))
	assert_vector(patch.scale).is_equal_approx(
		Vector2(0.5 / per_patch.x, 0.5 / per_patch.y) * zoom, Vector2.ONE * 0.001
	)


## A defence's `Head` is the intact one at every stage but KRITISK, where a sheet with a
## `head_dmg2` (row 114) shows that: the same direction, at its mount.
func _check_heads(page: Control, sheet: IsoSheetDef, stage: int) -> void:
	var part: StringName = &"head_dmg2" if stage == 2 and sheet.has_part(&"head_dmg2") else &"head"
	var heads: Array[Node] = page.find_children("Head", "Sprite2D", true, false)
	assert_int(heads.size()).is_equal(2 * SECTIONS.size())
	for head: Sprite2D in heads:
		var section: Node = head.get_node("../../../..")
		var triad: int = TRIAD_OF[_triad_name(section)]
		var message: String = "%s stage %d" % [sheet.art_id, stage]
		assert_that(head.region_rect).override_failure_message(message).is_equal(
			Rect2(page.atlas.region(sheet.art_id, part, 8, triad))
		)
		assert_vector(head.position).override_failure_message(message).is_equal_approx(
			sheet.mount(0) * ART_SCALE * _zoom(section), Vector2.ONE * 0.01
		)


## The Redoubt's and the Rail Battery's head face down the screen, at the tank in front, and stand
## at their mount.
func test_the_defences_head_faces_the_tank_in_front_at_its_mount() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	for id: String in ARMED:
		await _show(page, id)
		var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(StringName(id))
		for section: Node in page.get_node("Scroll/Content/Grass").get_children():
			var zoom: float = _zoom(section)
			var triad: int = TRIAD_OF[_triad_name(section)]
			var head: Sprite2D = section.get_node("Scene/Rigs/Building/Head")
			var atlas: IsoAtlas = page.atlas
			assert_that(head.region_rect).is_equal(
				Rect2(atlas.region(StringName(id), &"head", 8, triad))
			)
			assert_vector(head.position).is_equal_approx(
				sheet.mount(0) * ART_SCALE * zoom, Vector2.ONE * 0.01
			)
			assert_bool(head.region_rect.has_area()).is_true()


## Signal in the first row of each zoom and Kobolt in the second: the key triad of the Derrick
## League's frames is replaced by the player's in the atlas, so the Signal hull has Signal's mid
## colour and none of Kobolt's, and the Kobolt hull the other way round.
func test_the_two_triads_are_the_two_players_of_the_atlas() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	for id: String in ["headquarters", "renew_hq"]:
		await _show(page, id)
		_check_triads(page, StringName(id))


## The key triad of the building's faction is replaced by the player's: Signal's mid colour in the
## first row of each zoom, Kobolt's in the second (the Lumen Accord's own triad stays Kobolt's).
func _check_triads(page: Control, id: StringName) -> void:
	var sheet: IsoSheetDef = (load(IsoIndex.PATH) as IsoIndex).sheet(id)
	var image: Image = page.atlas.texture().get_image()
	var signal_region: Rect2i = page.atlas.region(id, &"hull", -1, 0)
	var kobolt_region: Rect2i = page.atlas.region(id, &"hull", -1, 1)
	assert_bool(signal_region != kobolt_region).is_true()
	assert_vector(Vector2(signal_region.size)).is_equal(
		Vector2(sheet.frame_size(&"hull")) * page.atlas.bake_scale()
	)
	if sheet.png:
		# A pre-rendered building (ADR 0053) is recoloured by the GPU pass, which does not run under
		# the dummy renderer: headless, both players' slots stay in the sentinel (P644a2's note).
		# The key is lit and shaded, so it is measured by the twin's coverage, not one exact tone.
		for region: Rect2i in [signal_region, kobolt_region]:
			assert_float(TeamRecolour.coverage(image.get_region(region))).is_greater(100.0)
	else:
		assert_int(_pixels_near(image, signal_region, SIGNAL_MID)).is_greater(100)
		assert_int(_pixels_near(image, signal_region, KOBOLT_MID)).is_equal(0)
		assert_int(_pixels_near(image, kobolt_region, KOBOLT_MID)).is_greater(100)
		assert_int(_pixels_near(image, kobolt_region, SIGNAL_MID)).is_equal(0)
	# And the sections use them: the first of each zoom is Signal's, the second Kobolt's.
	for ground: String in ["Grass", "Sand"]:
		for section: Node in page.get_node("Scroll/Content/" + ground).get_children():
			var hull: Sprite2D = section.get_node("Scene/Rigs/Building/Hull")
			var triad: int = TRIAD_OF[_triad_name(section)]
			assert_that(hull.region_rect).is_equal(Rect2(page.atlas.region(id, &"hull", -1, triad)))


## Every scene is inside its half of the screen and under the one before it, and the first is
## clear of the corner buttons, on the tightest 16:9 phone, a wider one and a 4:3 tablet.
func test_every_scene_fits_its_ground_and_keeps_clear_of_the_buttons_at_three_sizes() -> void:
	for base: Vector2 in BASES:
		var gallery: Control = await _open_gallery(base)
		var page: Control = await _build_page(gallery)
		var problems: Array[String] = []
		var corners: Array[Rect2] = _corner_buttons(gallery)
		for id: String in [
			"barracks",
			"defence_turret",
			"headquarters",
			"fossil_strike",
			"renew_barracks",
			"renew_defence",
			"renew_power",
			"renew_strike",
		]:
			await _show(page, id)
			for ground_name: String in ["Grass", "Sand"]:
				var ground: ColorRect = page.get_node("Scroll/Content/" + ground_name)
				var half: Rect2 = ground.get_global_rect()
				var last_bottom: float = -INF
				for section: Node in ground.get_children():
					var box: Rect2 = _scene_box(section.get_node("Scene"))
					var label: String = "%s %s %s" % [id, ground_name, section.name]
					if box.position.x < half.position.x or box.end.x > half.end.x:
						problems.append(label + " is outside its ground")
					if box.position.y < last_bottom - 0.5:
						problems.append(label + " overlaps the section before it")
					last_bottom = box.end.y
					if section == ground.get_child(0):
						for corner: Rect2 in corners:
							if box.intersects(corner):
								problems.append(label + " is under a button")
		assert_array(problems).override_failure_message(str(base)).is_empty()
		gallery.get_parent().free()


## Both factions' buildings build: the Lumen Accord's eight stand beside the Derrick League's,
## each with the tank of its own faction (the Lumen Accord's is P99's blockout until P102).
func test_every_building_of_both_factions_builds_with_frames_for_every_sprite() -> void:
	var gallery: Control = await _open_gallery()
	var page: Control = await _build_page(gallery)
	var seen: int = 0
	for step: int in _building_paths().size():
		for sprite: Sprite2D in page.find_children("*", "Sprite2D", true, false):
			if sprite.name in [&"Shadow", &"Hull", &"Turret", &"Head"]:
				(
					assert_bool(sprite.region_rect.has_area())
					. override_failure_message(
						"%s %s" % [(page.get_node("Title") as Label).text, sprite.get_path()]
					)
					. is_true()
				)
				seen += 1
		assert_bool(page.atlas.is_empty()).is_false()
		page.get_node("Next").pressed.emit()
	assert_int(seen).is_greater_equal(16 * 2 * SECTIONS.size() * 8)


## The sprites of a rig are regions of the atlas, drawn at the zoom, standing on the rig's origin.
func _check_rig(
	page: Control, rig: Node2D, sheet: IsoSheetDef, dir: int, zoom: float, triad: int
) -> void:
	var atlas: IsoAtlas = page.atlas
	var scale_px: float = ART_SCALE * zoom / atlas.bake_scale()
	for sprite: Sprite2D in rig.get_children():
		var part: StringName = StringName(String(sprite.name).to_lower())
		var frame: int = dir if part in [&"shadow", &"hull"] else (8 if part == &"head" else dir)
		var region: Rect2i = atlas.region(sheet.art_id, part, frame, triad)
		var message: String = "%s %s" % [rig.get_path(), part]
		assert_bool(region.has_area()).override_failure_message(message).is_true()
		assert_that(sprite.region_rect).override_failure_message(message).is_equal(Rect2(region))
		assert_bool(sprite.region_enabled).is_true()
		assert_bool(sprite.centered).is_false()
		assert_object(sprite.texture).is_same(atlas.texture_for(part))  # A shadow: page 2.
		assert_vector(sprite.scale).override_failure_message(message).is_equal_approx(
			Vector2.ONE * scale_px, Vector2.ONE * 0.0001
		)
		# A directional frame is trimmed to its box (P306): it starts at the box, not the canvas.
		var corner: Vector2 = Vector2.ZERO
		if sheet.has_boxes(part):
			corner = Vector2(sheet.frame_box(part, frame, 0).position)
		assert_vector(sprite.offset).override_failure_message(message).is_equal_approx(
			(corner - Vector2(sheet.origin(part))) * atlas.bake_scale(), Vector2.ONE * 0.01
		)
		assert_int(sprite.z_index).override_failure_message(message).is_equal(
			-1 if part == &"shadow" else 0
		)


## The rectangle every sprite of a scene covers, in global coordinates.
func _scene_box(scene: Node2D) -> Rect2:
	var box: Rect2 = Rect2()
	var first: bool = true
	for sprite: Sprite2D in scene.find_children("*", "Sprite2D", true, false):
		var size: Vector2 = (
			sprite.region_rect.size if sprite.region_enabled else sprite.texture.get_size()
		)
		var rect: Rect2 = sprite.get_global_transform() * Rect2(sprite.offset, size)
		box = rect if first else box.merge(rect)
		first = false
	return box


func _pixels_near(image: Image, region: Rect2i, hex: String) -> int:
	var want: Color = Color(hex)
	var count: int = 0
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x):
			var pixel: Color = image.get_pixel(x, y)
			if (
				pixel.a > 0.95
				and absf(pixel.r - want.r) + absf(pixel.g - want.g) + absf(pixel.b - want.b) < 0.06
			):
				count += 1
	return count


func _zoom(section: Node) -> float:
	return ZOOM_OF[String(section.name).substr(
		0, String(section.name).length() - _triad_name(section).length()
	)]


func _triad_name(section: Node) -> String:
	return "Signal" if String(section.name).ends_with("Signal") else "Kobolt"


## The models of the buildings, in the page's order.
func _building_paths() -> Array[String]:
	var found: Array[String] = []
	for path: String in ArtGen.model_paths():
		if (load(path) as ArtModel).category == &"bld":
			found.append(path)
	return found


## The art ids of the buildings of both factions, in the page's order.
func _building_ids() -> Array[String]:
	var found: Array[String] = []
	for path: String in _building_paths():
		found.append(path.get_file().get_basename())
	return found


## Presses Next until the page shows the building `id`.
func _show(page: Control, id: String) -> void:
	for step: int in _building_paths().size():
		if (page.get_node("Title") as Label).text.contains(": %s (" % id):
			return
		page.get_node("Next").pressed.emit()
	assert_str((page.get_node("Title") as Label).text).contains(": %s (" % id)
	await await_idle_frame()


func _corner_buttons(gallery: Control) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for button: Control in [gallery.get_node("%BackButton"), gallery.get_node("%PageButton")]:
		rects.append(button.get_global_rect())
	return rects


func _node_name(node: Node) -> String:
	return String(node.name)


func _assert_quit_on_go_back_restored() -> void:
	var restored: bool = get_tree().quit_on_go_back
	assert_bool(restored).override_failure_message("quit_on_go_back leaked").is_false()


## The page, shown: the page button pressed once from the Units page.
func _build_page(gallery: Control) -> Control:
	for step: int in BUILD_PAGE:
		gallery.get_node("%PageButton").pressed.emit()
	await await_idle_frame()
	return gallery.get_node("BuildingsPage")


## The gallery in a parent of `base_size`, the base size of a 16:9 phone unless given.
func _open_gallery(base_size: Vector2 = Vector2(1280, 720)) -> Control:
	var gallery: Control = auto_free((load(GALLERY_PATH) as PackedScene).instantiate())
	var parent: Control = auto_free(Control.new())
	parent.size = base_size
	add_child(parent)
	parent.add_child(gallery)
	await await_idle_frame()
	return gallery
