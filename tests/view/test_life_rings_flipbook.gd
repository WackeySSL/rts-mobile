extends "res://tests/view/support/damage_fx_suite.gd"
## P764 (ADR 0059, plan P764): the life rings draw the baked flipbooks of the page instead of the
## hand-drawn life sprites. DamageFx's smoke, soot and crater smoke, CollapseFx's dust, PuffFx's
## muzzle puff (and AirFx's stack smoke, in test_air_fx.gd) play their strip once over a puff's life
## by `FxRegions.once_frame`, with the strip's base anchor on the puff's source point at birth, a
## constant scale that ends as wide as the old sprite did (within 10%; the strips swell by
## themselves), and no growth. The kinds that did not change still draw their life regions.
## Fixture: support/damage_fx_suite.gd (Barracks on a crafted sheet).

const FOOT: Rect2i = Rect2i(3, 3, 2, 2)
const SPOT: Vector2 = Vector2(1234.5, 876.25)
const LOOK: int = 0x2A5B3C1D
## Fractions of a life that the late frames (12 to 15 of 16) span.
const LATE: Array[float] = [0.75, 0.8, 0.85, 0.9, 0.95, 0.999]

var _page: FxPage = FxPage.shared()


func before_test() -> void:
	_open([[1, 4, 4]])
	_only(1)


## The strips measure what `FxRegions.FILL` says: the mean width of the opaque extent (alpha above
## 32 of 255) of frames 12 to 15, as a share of the cell.
func test_the_fills_are_what_the_strips_measure() -> void:
	for kind: StringName in FxRegions.FILL:
		var fill: float = _late_fill(kind)
		(
			assert_float(FxRegions.FILL[kind])
			. override_failure_message("%s measures %.4f" % [kind, fill])
			. is_equal_approx(fill, 0.0015)
		)
	assert_float(EffectsLayer.SMOKE_FILL).is_equal(FxRegions.FILL[&"explosion_smoke"])
	assert_float(EffectsLayer.DUST_FILL).is_equal(FxRegions.FILL[&"dust"])


## DamageFx's three flipbook styles: the cell by age (birth, middle, end), the base on the spot, the
## late width within 10% of the sprite's, and no growth.
func test_damage_smoke_soot_and_crater_smoke_are_their_strips() -> void:
	var fx: DamageFx = DamageFx.new()
	fx.read(DATA)
	var grown: Vector2 = Vector2(DATA.emit_grow_from, DATA.emit_grow_to)
	_flipbook_checks(fx.ring, DamageFx.Style.SMOKE, DamageFx.K_SMOKE, &"smoke", 42.0, grown)
	_flipbook_checks(fx.ring, DamageFx.Style.SOOT, DamageFx.K_SOOT, &"soot", 42.0, grown)
	_flipbook_checks(fx.ring, DamageFx.Style.CRATER_SMOKE, DamageFx.K_SMOKE, &"smoke", 42.0, grown)


func test_the_collapse_dust_is_the_dust_strip() -> void:
	var fx: CollapseFx = CollapseFx.new()
	fx.read(DATA)
	_flipbook_checks(
		fx.ring, CollapseFx.Style.DUST, CollapseFx.K_DUST, &"dust", 64.0, DATA.collapse_dust_grow
	)


func test_the_muzzle_puff_is_the_smoke_strip() -> void:
	var fx: PuffFx = PuffFx.new()
	fx.read(DATA)
	_flipbook_checks(
		fx.ring, PuffFx.Style.MUZZLE, PuffFx.K_PUFF, &"smoke", 22.0, DATA.muzzle_smoke_grow
	)


## The kinds that stay sprites still draw their life regions, one per look, mirrored as before.
func test_the_unswitched_kinds_still_draw_their_life_regions() -> void:
	var cases: Array = [
		[DamageFx.new().ring, DamageFx.KINDS, [DamageFx.K_SMOKE, DamageFx.K_SOOT]],
		[CollapseFx.new().ring, CollapseFx.KINDS, [CollapseFx.K_DUST]],
		[PuffFx.new().ring, PuffFx.KINDS, [PuffFx.K_PUFF]],
	]
	for case: Array in cases:
		var ring: FxRing = case[0]
		var names: Array[StringName] = case[1]
		for kind: int in names.size():
			if (case[2] as Array).has(kind):
				continue
			var note: String = String(names[kind])
			for frame: int in LifeRegions.FRAMES[names[kind]]:
				var region: Rect2 = ring._regions[ring._first[kind] + frame]
				assert_that(region).override_failure_message(note).is_equal(
					_page.life_region(names[kind], frame)
				)
			assert_int(ring._anim[kind]).override_failure_message(note).is_equal(1)
			assert_that(ring._anchors[kind]).override_failure_message(note).is_equal(
				LifeRegions.ANCHOR[names[kind]]
			)
			assert_str(String(ring._strip[kind])).override_failure_message(note).is_empty()
	# A flipbook is never mirrored (the light is baked); a sprite that may be, still is.
	var damage: FxRing = DamageFx.new().ring
	assert_int(damage._mirror[DamageFx.K_SMOKE]).is_equal(0)
	assert_int(damage._mirror[DamageFx.K_FIRE]).is_equal(
		1 if LifeRegions.mirrorable(&"fire") else 0
	)


## Round 2: DamageFx's smoke and crater smoke are the smoke strip darkened by `damage_smoke_tint`
## (SKADET's smoke is its only cue and the pale strip hides on olive ground): quad rgb is the tint,
## alpha is the puff's. Soot, the flames and the other rings keep the white colour.
func test_the_damage_smoke_and_crater_smoke_quads_are_tinted_and_the_rest_are_not() -> void:
	var tint: Color = DATA.damage_smoke_tint
	_hp(1, 60)
	_only(1)
	_run(START, START + 45)
	var centre: Vector2 = _centre(1)
	_air.damage().add_crater_offsets(
		_life, 1, centre, PackedVector2Array([Vector2(10.0, 0.0)]), FOOT, 1, START + 45
	)
	_run(START + 45, START + 80)
	_frame(START + 80, 0.0)
	var ring: FxRing = _air.damage().ring
	var seen: Dictionary[int, int] = {}
	for index: int in ring.quad_count():
		var color: Color = ring.quad_color(index)
		var kind: int = ring.quad_kind(index)
		assert_float(color.a).is_equal(ring.quad_alpha(index))
		if kind == DamageFx.K_SMOKE:
			assert_float(color.r).is_equal_approx(tint.r, 0.0001)
			assert_float(color.g).is_equal_approx(tint.g, 0.0001)
			assert_float(color.b).is_equal_approx(tint.b, 0.0001)
		else:
			assert_that(Color(color.r, color.g, color.b)).is_equal(Color.WHITE)
		seen[kind] = seen.get(kind, 0) + 1
	assert_int(seen.get(DamageFx.K_SMOKE, 0)).is_greater(1)
	# Both smoke styles carry it; the others, and every other ring, stay white.
	var fx: DamageFx = DamageFx.new()
	fx.read(DATA)
	for style: int in DamageFx.Style.size():
		var want: Color = (
			tint if style in [DamageFx.Style.SMOKE, DamageFx.Style.CRATER_SMOKE] else Color.WHITE
		)
		assert_that(fx.ring._s_tint[style]).is_equal(Color(want.r, want.g, want.b, 1.0))
	var puff: PuffFx = PuffFx.new()
	puff.read(DATA)  # The muzzle puff stays pale.
	for style: int in PuffFx.Style.size():
		assert_that(puff.ring._s_tint[style]).is_equal(Color.WHITE)
	var dust: CollapseFx = CollapseFx.new()
	dust.read(DATA)
	for style: int in CollapseFx.Style.size():
		assert_that(dust.ring._s_tint[style]).is_equal(Color.WHITE)


## A strip the page left out leaves the kind on its sprite, with its old growth.
func test_a_strip_left_out_of_the_page_keeps_the_sprite_and_its_growth() -> void:
	var ring: FxRing = FxRing.new()
	ring.setup([&"smoke"], 1)
	var strips: Dictionary[StringName, Image] = FxPage.load_strips()
	strips[&"smoke"] = null
	var held: FxPage = FxPage._shared
	FxPage._shared = FxPage.build(strips)
	var switched: bool = ring.set_flipbook(0, &"smoke")
	FxPage._shared = held
	assert_bool(switched).is_false()
	assert_that(ring.flip_grow(0, Vector2(0.6, 1.2))).is_equal(Vector2(0.6, 1.2))
	assert_int(ring._anim[0]).is_equal(1)
	# Without the strip DamageFx keeps the dark life sprite, which the tint would turn black.
	FxPage._shared = FxPage.build(strips)
	var fx: DamageFx = DamageFx.new()
	fx.read(DATA)
	FxPage._shared = held
	for style: int in [DamageFx.Style.SMOKE, DamageFx.Style.CRATER_SMOKE]:
		assert_that(fx.ring._s_tint[style]).is_equal(Color.WHITE)


## A mirrorable sprite kind (the fire) that is switched to a strip stops being mirrored, though
## its look asks for it: the light of a flipbook is baked.
func test_a_mirrorable_kind_switched_to_a_strip_is_never_mirrored() -> void:
	var ring: FxRing = FxRing.new()
	ring.setup([&"fire"], 1)
	ring.set_style(0, 0, 1000.0, 0.0, 0.0, Vector2.ONE, 1.0, 0.0)
	ring.size_to(4)
	assert_int(ring._mirror[0]).is_equal(1)  # A sprite of this kind may be mirrored.
	assert_bool(ring.set_flipbook(0, &"smoke")).is_true()
	assert_int(ring._mirror[0]).is_equal(0)
	ring.add(0, Vector2.ZERO, 0.0, 0x10000, 1)  # Its look and the caller both ask for a mirror.
	ring.plan(100.0)
	assert_int(ring.quad_count()).is_equal(1)
	assert_bool(ring.quad_flipped(0)).is_false()


## At a SKADET building the smoke is born with its base on the damage point. A gas point also
## burns its jet with a weak glow (B26, the one exception to "SKADET is smoke only").
func test_the_smoke_of_a_skadet_building_is_born_on_its_damage_point() -> void:
	_hp(1, 60)
	_only(1)
	_run(START, START + 45)
	var burning: int = _first_point(1)
	var ring: FxRing = _air.damage().ring
	var seen: int = 0
	for slot: int in ring.count():
		var style: int = ring.puff_style(slot)
		if style != DamageFx.Style.SMOKE:
			assert_int(style).is_in([DamageFx.Style.JET, DamageFx.Style.GLOW_JET])
			continue
		_born_on(ring, slot, DamageFx.K_SMOKE, &"smoke", _spot(1, burning))
		seen += 1
	assert_int(seen).is_greater(1)


## At KRITISK every burning point of a building smokes soot, born on the point (the host's own).
func test_the_soot_of_a_kritisk_building_is_born_on_each_burning_point() -> void:
	_hp(1, 20)
	_only(1)
	_run(START, START + 60)
	var ring: FxRing = _air.damage().ring
	var first: int = _first_point(1)
	var spots: Array[Vector2] = []
	for step: int in 3:  # damage_burning_points[1]: up to three burn.
		spots.append(_spot(1, 1 + (first - 1 + step) % 4))
	var soots: int = 0
	var flames: int = 0
	for slot: int in ring.count():
		if ring.puff_style(slot) == DamageFx.Style.SOOT:
			assert_bool(spots.has(ring.puff_at(slot))).is_true()
			_born_on(ring, slot, DamageFx.K_SOOT, &"soot", ring.puff_at(slot))
			soots += 1
		elif ring.puff_style(slot) == DamageFx.Style.FIRE_BIG:
			flames += 1
	assert_int(soots).is_greater(2)
	assert_int(flames).is_greater(0)  # The flames stay the life atlas's sprites until P771.
	assert_str(String(ring._strip[DamageFx.K_FIRE])).is_empty()


## A crater's smoke is born on the ground point of the damage points, base on it.
func test_the_crater_smoke_is_born_on_the_ground_point() -> void:
	_run(START, START + 1)
	var centre: Vector2 = _centre(1)
	var offsets: PackedVector2Array = PackedVector2Array([Vector2(10.0, 0.0), Vector2(-20.0, 0.0)])
	_air.damage().add_crater_offsets(_life, 1, centre, offsets, FOOT, 1, START)
	_run(START + 1, START + 40)
	var ring: FxRing = _air.damage().ring
	var smokes: int = 0
	for slot: int in ring.count():
		if ring.puff_style(slot) != DamageFx.Style.CRATER_SMOKE:
			continue
		var at: Vector2 = ring.puff_at(slot)
		(
			assert_bool(
				at.is_equal_approx(centre + offsets[0]) or at.is_equal_approx(centre + offsets[1])
			)
			. is_true()
		)
		_born_on(ring, slot, DamageFx.K_SMOKE, &"smoke", at)
		smokes += 1
	assert_int(smokes).is_greater(1)


## A collapse's dust stands on the ground diamond of its footprint, base on the point.
func test_the_collapse_dust_stands_on_the_ground_point() -> void:
	_open([[1, 4, 4], [2, 24, 24], [1, 2, 20]], [0, 0, 0, 0, 0], true)  # Another to outlive it.
	_runner.run_ticks(1)
	var centre: Vector2 = _centre(1)  # Gone from the snapshot once it has fallen.
	_runner.world.hp[_runner.world.index_of(1)] = 0
	_runner.run_ticks(1)
	var ring: FxRing = _air.collapses().ring
	var dust: int = 0
	for tick: int in 16:  # The dust is born inside 250 to 900 ms of the DIED, each puff 450 ms.
		_runner.run_ticks(1)
		for slot: int in ring.count():
			if ring.puff_style(slot) != CollapseFx.Style.DUST:
				continue
			var off: Vector2 = ring.puff_at(slot) - centre  # Within the footprint's diamond.
			var share: float = (
				absf(off.x) / IsoProjection.HALF_W + absf(off.y) / IsoProjection.HALF_H
			)
			assert_float(share).is_less_equal(4.001)  # The footprint is at most 4 tiles wide.
			_born_on(ring, slot, CollapseFx.K_DUST, &"dust", ring.puff_at(slot))
			dust += 1
	assert_int(dust).is_greater(0)


# A ring's flipbook style: the cell of birth, middle and end, the base on the spot, the late widths
# against the old sprite's, and a scale that does not grow.
func _flipbook_checks(
	ring: FxRing, style: int, kind: int, strip: StringName, old_px: float, grow: Vector2
) -> void:
	var life: float = ring._s_life[style]
	assert_float(life).is_greater(0.0)
	ring.size_to(4)
	ring.clear()
	ring.add(style, SPOT, 0.0, LOOK)
	for case: Array in [[0.0, 0], [life * 0.5, 8], [life - 1.0, 15]]:
		ring.plan(case[0])
		var note: String = "%s at %.0f ms" % [strip, case[0]]
		assert_int(ring.quad_count()).override_failure_message(note).is_equal(1)
		assert_int(ring.quad_kind(0)).is_equal(kind)
		assert_int(ring.quad_frame(0)).override_failure_message(note).is_equal(case[1])
		assert_that(ring.quad_region(0)).override_failure_message(note).is_equal(
			_page.frame_region(strip, case[1])
		)
		assert_bool(ring.quad_flipped(0)).is_false()
	ring.plan(0.0)  # At birth the base anchor is on the source point, within a pixel.
	var rect: Rect2 = ring.quad_rect(0)
	var base: Vector2 = rect.position + FxRegions.anchor(strip) * (rect.size.x / FxRegions.CELL)
	assert_float(base.distance_to(SPOT)).is_less(1.0)
	assert_float(rect.size.x).is_equal_approx(
		FxRegions.CELL * FxRegions.late_scale(strip, old_px, grow), 0.001
	)
	for t: float in LATE:  # Same side all life (no growth), as wide as the sprite was late on.
		ring.plan(life * t)
		var side: float = ring.quad_rect(0).size.x
		assert_float(side).is_equal_approx(rect.size.x, 0.001)
		var ratio: float = side * FxRegions.FILL[strip] / (old_px * lerpf(grow.x, grow.y, t))
		(
			assert_float(ratio)
			. override_failure_message("%s at %.2f: %.3f" % [strip, t, ratio])
			. is_between(0.9, 1.1)
		)


# Puff `slot` of `ring` planned at its birth: its quad's base is on `spot` (within a pixel) and its
# cell is the strip's first.
func _born_on(ring: FxRing, slot: int, kind: int, strip: StringName, spot: Vector2) -> void:
	assert_vector(ring.puff_at(slot)).is_equal_approx(spot, Vector2(0.01, 0.01))
	var born: float = ring.puff_born(slot)
	ring.plan(born)
	var index: int = 0  # Quads come oldest first, only the puffs alive at `born`.
	for before: int in slot:
		if LifeClock.age_ms(born, ring.puff_born(before)) < ring._s_life[ring.puff_style(before)]:
			index += 1
	assert_int(ring.quad_kind(index)).is_equal(kind)
	assert_that(ring.quad_region(index)).is_equal(_page.frame_region(strip, 0))
	var rect: Rect2 = ring.quad_rect(index)
	var base: Vector2 = rect.position + FxRegions.anchor(strip) * (rect.size.x / FxRegions.CELL)
	assert_float(base.distance_to(spot)).is_less(1.0)


# The mean visible width of frames 12 to 15 of strip `kind` as a share of the cell: the opaque
# extent (alpha above 32 of 255), read from the strip's own image.
func _late_fill(kind: StringName) -> float:
	var image: Image = (load(FxRegions.path(kind)) as Texture2D).get_image()
	var total: float = 0.0
	for frame: int in range(12, FxRegions.FRAMES):
		var first: int = FxRegions.CELL
		var last: int = -1
		for x: int in FxRegions.CELL:
			for y: int in FxRegions.CELL:
				if image.get_pixel(frame * FxRegions.CELL + x, y).a8 > 32:
					first = mini(first, x)
					last = maxi(last, x)
		total += float(last - first + 1) / float(FxRegions.CELL)
	return total / float(FxRegions.FRAMES - 12)
