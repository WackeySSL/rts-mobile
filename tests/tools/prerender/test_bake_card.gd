extends GdUnitTestSuite
## The item card of a pre-rendered building (plan row P644d, ADR 0053 sections 4 and 5): the SVG
## card's plate, grid and corner with the building's bake on it, the key in the faction colour.

const IDS: Array[StringName] = [
	&"headquarters",
	&"refinery",
	&"vehicle_factory",
	&"fossil_airfield",
	&"fossil_space",
	&"fossil_strike"
]


func _sheet(id: StringName) -> IsoSheetDef:
	return (load(IsoIndex.PATH) as IsoIndex).sheet(id)


func _plate(faction: StringName) -> Image:
	var image: Image = Image.new()
	image.load_svg_from_string(ArtIcon.plate(faction))
	image.convert(Image.FORMAT_RGBA8)
	return image


## The committed card is what `BakeCard` makes of the committed frames, byte for byte in pixels: a
## card cannot drift from its building without its manifest line failing too.
func test_each_committed_card_is_the_bake_of_its_frames() -> void:
	for id: StringName in IDS:
		var sheet: IsoSheetDef = _sheet(id)
		assert_str(sheet.icon).is_equal("res://assets/art/iso/icons/item_%s.png" % id)
		var made: Image = BakeCard.card(sheet)
		assert_object(made.get_size()).is_equal(Vector2i(ArtIcon.SIZE, ArtIcon.SIZE))
		var committed: Image = IsoAtlas.read_png(sheet.icon)
		(
			assert_bool(made.get_data() == committed.get_data())
			. override_failure_message(String(id))
			. is_true()
		)


## Outside the picture's box the card is the SVG card's plate exactly, so both kinds of card
## share one look; inside it the building is drawn.
func test_the_card_keeps_the_svg_plate_around_the_picture() -> void:
	var sheet: IsoSheetDef = _sheet(&"headquarters")
	var card: Image = BakeCard.card(sheet)
	var plate: Image = _plate(sheet.faction)
	var box: Rect2i = Rect2i(
		Vector2i((Vector2.ONE * ArtIcon.SIZE - ArtIcon.FIT_PX) / 2.0) - Vector2i.ONE,
		Vector2i(ArtIcon.FIT_PX) + Vector2i(2, 2)
	)
	var inside: int = 0
	for y: int in ArtIcon.SIZE:
		for x: int in ArtIcon.SIZE:
			if card.get_pixel(x, y) == plate.get_pixel(x, y):
				continue
			(
				assert_bool(box.has_point(Vector2i(x, y)))
				. override_failure_message("(%d, %d) differs outside the picture" % [x, y])
				. is_true()
			)
			inside += 1
	assert_int(inside).is_greater(2000)


## No sentinel key is left on a card: the team paint wears the faction's fixed colour (ADR 0050
## section 3), and a good share of the picture does.
func test_the_key_is_in_the_faction_colour() -> void:
	var orange: Color = Color(ArtPalette.tone(&"fossil", ArtPalette.FACTION, ArtPalette.LEFT))
	for id: StringName in IDS:
		var card: Image = BakeCard.card(_sheet(id))
		var share: float = TeamRecolour.coverage(card) / float(ArtIcon.SIZE * ArtIcon.SIZE)
		# Only the twin's residue on a few edge texels (about 1 team pixel a card) may stay.
		assert_float(share).override_failure_message(String(id)).is_less(0.001)
		var near: int = 0
		for y: int in ArtIcon.SIZE:
			for x: int in ArtIcon.SIZE:
				var c: Color = card.get_pixel(x, y)
				if absf(c.h - orange.h) < 0.03 and c.s > 0.5 and c.v > 0.3:
					near += 1
		assert_int(near).override_failure_message(String(id)).is_greater(150)


## The moving element stands at rest in the card, as `ArtIcon.card` has it: frame 0 of the anim.
func test_an_animated_building_draws_its_first_anim_frame() -> void:
	var sheet: IsoSheetDef = _sheet(&"fossil_space")
	var sources: PackedStringArray = BakeCard.sources(sheet)
	assert_array(Array(sources)).contains_exactly(
		[
			sheet.path(&"shadow", -1),
			sheet.path(&"hull", -1),
			"res://assets/art/iso/fossil/bld/fossil_space_anim_f0.png"
		]
	)
	assert_int(BakeCard.sources(_sheet(&"refinery")).size()).is_equal(2)


## A building with a turning head shows it on its card, as the SVG card does (`ArtIcon.card`): the
## head's `HEAD_DIR` frame, seated at the sheet's mount over the hull (P646b).
func test_a_head_building_seats_its_head_on_the_card() -> void:
	var sheet: IsoSheetDef = IsoSheetDef.new()
	sheet.art_id = &"t"
	sheet.faction = &"fossil"
	sheet.category = &"bld"
	sheet.parts = PackedStringArray(["hull", "head", "dmg2", "shadow"])
	sheet.counts = PackedInt32Array([1, 16, 1, 1])
	sheet.png = true
	assert_array(BakeCard.parts(sheet)).is_equal([&"shadow", &"hull", &"head"])
	var sources: PackedStringArray = BakeCard.sources(sheet)
	assert_str(sources[2]).is_equal(sheet.path(&"head", BakeCard.HEAD_DIR))
	assert_array(BakeCard.parts(_sheet(&"refinery"))).is_equal([&"shadow", &"hull"])
