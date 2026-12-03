# gdlint: ignore=max-public-methods
class_name FxRing
extends RefCounted
## A ring of puffs in packed arrays (ADR 0029 section 6, plan P148): the damage ring of `AirFx`,
## and the shape the collapse and hit rings of P165 and P166 take, so each adds its ring with one
## line. A puff is a slot of the arrays (its sprite style, birth, spot and look); a style says which
## sprite it is and how it lives (`set_style`). The ring plans one quad per live puff for a frame
## and paints them into a `CanvasItem` that the owner passes, from the effects page (FxPage). It
## makes no object after `setup`, and reads only match time, so a run is the same on every
## device. A tick `compact`s the puffs that have lived out away, so a full ring loses its oldest
## live puff only when it holds nothing else. `draw` has three passes (the glow under all, then
## the clouds, then the flames and sparks), each kind of sprite in one of them (`set_pass`). View
## only.
## A kind may be coded (`set_coded`, P771): its quads are the shader's flames, glow or jet, drawn by
## `draw_coded` into the host's FxUber item over the UV cell (the box and anchor of the plan are the
## sprite's; the flame's base is cut to the anchor, `coded_rect`). `draw` skips them unless
## `use_sprites` is set (reduced effects: no material), when they draw as their sprites.
## A kind may be a flipbook (plan P751, ADR 0059): each look (variant) has `frames` frames, shown
## by the puff's age, once over its life or looped at a frame time from a phase that
## `LifeClock.pick` takes from the puff's look (`set_animation`). Every kind starts with one frame,
## so a kind nobody animates looks as before. Each quad also gives its age fraction and its seed
## (`quad_age`, `quad_seed`), which a shader may read from the vertex colour (P770). The ring's
## API is its pooled arrays' accessors, so it passes gdlint's 20 public methods (the first line).

const GLOW: int = 0  ## The passes of `draw`.
const CLOUD: int = 1
const FLAME: int = 2
const PASSES: int = 3
## The salt of a looping flipbook's start frame: `LifeClock.pick(look, PHASE_SALT, frames)`.
const PHASE_SALT: int = 0x79
## The coded modes drawn first, with the glow (P281: the tinted glow is one).
const GLOWS: Array[int] = [FxShade.Mode.GLOW, FxShade.Mode.GLOW_TINT]

static var _draws: int = 0  ## Calls of `draw` so far, over all rings: the order they ran in.

## The coded kinds draw as their sprites in `draw`: set with `life.reduced` (no material then).
var use_sprites: bool = false
var _size: int = 0
var _head: int = 0
var _count: int = 0
var _quads: int = 0
var _drawn: PackedInt32Array = PackedInt32Array([0, 0, 0])  ## Quads the last `draw` of each.
var _drawn_coded: int = 0  ## Quads the last `draw_coded` painted.
var _stamp: PackedInt32Array = PackedInt32Array([0, 0, 0])  ## When the last `draw` of each ran.
# The sprite kinds: first region, frames, anchor and mirror permission of each.
var _regions: Array[Rect2] = []
var _first: PackedInt32Array = PackedInt32Array()
var _frames: PackedInt32Array = PackedInt32Array()
var _anchors: PackedVector2Array = PackedVector2Array()
var _mirror: PackedByteArray = PackedByteArray()
var _pass: PackedByteArray = PackedByteArray()  ## The pass each kind is drawn in.
var _coded: PackedByteArray = PackedByteArray()  ## The shader mode of each kind, 0 for a sprite.
var _uv: Rect2 = Rect2()  ## The UV cell of the page, inset by half a texel.
# The flipbook of each kind: frames per look, frame ms (0: once over the life), and loop or not.
var _anim: PackedInt32Array = PackedInt32Array()
var _anim_ms: PackedFloat32Array = PackedFloat32Array()
var _loop: PackedByteArray = PackedByteArray()
# The baked strip a kind was switched to (`set_flipbook`; &"" for a sprite), its old sprite's width.
var _strip: Array[StringName] = []
var _old_px: PackedFloat32Array = PackedFloat32Array()
# The styles: sprite kind, life ms, rise and drift px, growth from and to, alpha, hold ms.
var _s_kind: PackedInt32Array = PackedInt32Array()
var _s_life: PackedFloat32Array = PackedFloat32Array()
var _s_rise: PackedFloat32Array = PackedFloat32Array()
var _s_drift: PackedFloat32Array = PackedFloat32Array()
var _s_from: PackedFloat32Array = PackedFloat32Array()
var _s_to: PackedFloat32Array = PackedFloat32Array()
var _s_alpha: PackedFloat32Array = PackedFloat32Array()
var _s_hold: PackedFloat32Array = PackedFloat32Array()
var _s_tint: PackedColorArray = PackedColorArray()  ## The colour a style multiplies its quads by.
var _s_turn: PackedByteArray = PackedByteArray()  ## 1: its coded jets point along their move.
# The puffs.
var _born: PackedFloat64Array = PackedFloat64Array()  ## Match ms.
var _at: PackedVector2Array = PackedVector2Array()
var _style: PackedByteArray = PackedByteArray()
var _frame: PackedByteArray = PackedByteArray()
var _flip: PackedByteArray = PackedByteArray()
var _seed: PackedInt32Array = PackedInt32Array()  ## The look `add` was given.
# The plan.
var _q_rect: PackedFloat32Array = PackedFloat32Array()
var _q_kind: PackedByteArray = PackedByteArray()
var _q_frame: PackedInt32Array = PackedInt32Array()  ## The region after the kind's first.
var _q_flip: PackedByteArray = PackedByteArray()
var _q_alpha: PackedFloat32Array = PackedFloat32Array()
var _q_tint: PackedColorArray = PackedColorArray()
var _q_angle: PackedFloat32Array = PackedFloat32Array()  ## A turned jet's heading, radians.
var _q_age: PackedFloat32Array = PackedFloat32Array()
var _q_seed: PackedInt32Array = PackedInt32Array()


## Takes the sprite `kinds` (names of `LifeRegions`) the ring draws and `styles` styles.
func setup(kinds: Array[StringName], styles: int) -> void:
	var page: FxPage = FxPage.shared()
	_uv = page.uv_region()
	for kind: StringName in kinds:
		_first.append(_regions.size())
		_frames.append(LifeRegions.FRAMES[kind])
		_anchors.append(LifeRegions.ANCHOR[kind])
		_mirror.append(1 if LifeRegions.mirrorable(kind) else 0)
		_pass.append(FLAME)
		_coded.append(0)
		_anim.append(1)
		_anim_ms.append(0.0)
		_loop.append(0)
		_strip.append(&"")
		_old_px.append(page.life_region(kind, 0).size.x)
		for frame: int in LifeRegions.FRAMES[kind]:
			_regions.append(page.life_region(kind, frame))
	_s_life.resize(styles)
	_s_rise.resize(styles)
	_s_drift.resize(styles)
	_s_from.resize(styles)
	_s_to.resize(styles)
	_s_alpha.resize(styles)
	_s_hold.resize(styles)
	_s_tint.resize(styles)
	_s_tint.fill(Color.WHITE)
	_s_kind.resize(styles)
	_s_turn.resize(styles)


## Kind `kind` (an index of `setup`'s list) is drawn in pass `pass_of`.
func set_pass(kind: int, pass_of: int) -> void:
	_pass[kind] = pass_of


## Kind `kind` is drawn by the shader in `mode` (`FxShade.Mode`: FLAME, GLOW or JET) when
## `draw_coded` runs. Setup only.
func set_coded(kind: int, mode: int) -> void:
	_coded[kind] = mode


## Kind `kind` becomes a flipbook of `frames` frames per look. `regions` holds them look by look
## (look 0's frames, then look 1's, ...), so its size is a multiple of `frames`, and replaces the
## kind's regions. With `loop` false the frames play once over a puff's life; with `loop` true each
## lasts `frame_ms` and the puff starts at the frame `LifeClock.pick(look, PHASE_SALT, frames)`.
## Setup only: it may allocate.
func set_animation(
	kind: int, regions: Array[Rect2], frames: int, frame_ms: float, loop: bool
) -> void:
	assert(frames >= 1 and regions.size() >= frames and regions.size() % frames == 0)
	_first[kind] = _regions.size()
	_regions.append_array(regions)
	_frames[kind] = regions.size() / frames
	_anim[kind] = frames
	_anim_ms[kind] = maxf(frame_ms, 0.0)
	_loop[kind] = 1 if loop else 0


## Kind `kind` becomes the baked flipbook `strip` of the page (P764), played once over each puff's
## life, its base anchor (`FxRegions.anchor`) on the puff's spot, never mirrored (the light is
## baked). Returns false and leaves the sprite when the page left the strip out. Setup only.
func set_flipbook(kind: int, strip: StringName) -> bool:
	var regions: Array[Rect2] = []
	for frame: int in FxRegions.FRAMES:
		regions.append(FxPage.shared().frame_region(strip, frame))
	if regions[0].size == Vector2.ZERO:
		return false
	set_animation(kind, regions, FxRegions.FRAMES, 0.0, false)
	_anchors[kind] = FxRegions.anchor(strip)
	_mirror[kind] = 0
	_strip[kind] = strip
	return true


## The growth to give a style of `kind` that was meant for its sprite over `grow`: for a kind
## switched to a flipbook, a constant growth that ends as wide as the sprite did (the flipbook
## swells by itself, `FxRegions.late_scale`); else `grow`.
func flip_grow(kind: int, grow: Vector2) -> Vector2:
	if _strip[kind] == &"":
		return grow
	return Vector2.ONE * FxRegions.late_scale(_strip[kind], _old_px[kind], grow)


## Style `style` is sprite `kind`; a puff lives `life_ms`, rises `rise` px and drifts east `drift`
## px, grows from `grow_from` to `grow_to` times its frame and fades from `alpha`: linearly to 0,
## or, with `hold_ms` above 0, holding `alpha` for `hold_ms` and fading over the rest of its life.
func set_style(
	style: int,
	kind: int,
	life_ms: float,
	rise: float,
	drift: float,
	grow: Vector2,
	alpha: float,
	hold_ms: float
) -> void:
	_s_kind[style] = kind
	_s_life[style] = life_ms
	_s_rise[style] = rise
	_s_drift[style] = drift
	_s_from[style] = grow.x
	_s_to[style] = grow.y
	_s_alpha[style] = alpha
	_s_hold[style] = hold_ms


## Style `style` draws its quads multiplied by `tint` (rgb; the alpha stays the puff's), white by
## default. Setup or a tick's `read`: allocates nothing.
func set_tint(style: int, tint: Color) -> void:
	_s_tint[style] = Color(tint.r, tint.g, tint.b, 1.0)


## Style `style`'s coded jets point along their move (`drift` east, `rise` up): a streak flying off.
## Call after `set_style`. Allocates nothing.
func set_turn(style: int, on: bool) -> void:
	_s_turn[style] = 1 if on else 0


## Sets the slots of the ring (any change empties it): the guard, which a frame path may call.
func size_to(slots: int) -> void:
	if maxi(slots, 0) != _size:
		_resize(maxi(slots, 0))


## Makes the arrays for `slots` slots, once and whenever the quota changes.
func _resize(slots: int) -> void:
	_size = slots
	_born.resize(slots)
	_at.resize(slots)
	_style.resize(slots)
	_frame.resize(slots)
	_flip.resize(slots)
	_seed.resize(slots)
	_q_rect.resize(slots * 4)
	_q_kind.resize(slots)
	_q_frame.resize(slots)
	_q_flip.resize(slots)
	_q_alpha.resize(slots)
	_q_tint.resize(slots)
	_q_angle.resize(slots)
	_q_age.resize(slots)
	_q_seed.resize(slots)
	clear()


func clear() -> void:
	_head = 0
	_count = 0
	_quads = 0


## A puff of `style` born at `born_ms` of match time at `spot` (world px, the sprite's anchor).
## `look` picks the look (variant), a flipbook's start phase, and the mirroring when `flip` is -1
## and the sprite may be mirrored; a `flip` of 0 or 1 sets it (for a sprite that may be mirrored).
## It is kept as the puff's seed. The newest puff takes the next
## slot, which holds the oldest once the ring is full.
func add(style: int, spot: Vector2, born_ms: float, look: int, flip: int = -1) -> void:
	if _size == 0:
		return
	var kind: int = _s_kind[style]
	_born[_head] = born_ms
	_at[_head] = spot
	_style[_head] = style
	_frame[_head] = look % _frames[kind]
	_flip[_head] = ((look >> 16) if flip < 0 else flip) & _mirror[kind] & 1
	_seed[_head] = look & LifeClock.MASK31
	_head = (_head + 1) % _size
	_count = mini(_count + 1, _size)


## Drops the puffs that have lived out by match time `now_ms` (none, for a negative one) and, with a
## `kind` of 0 or more, every puff whose style is that sprite kind (an index of `setup`'s list),
## keeping the others in order. A tick calls it once, at the tick's time, before the tick's births;
## the switch to reduced effects takes the ambient kinds out of a mixed ring with `compact(-1.0,
## kind)`. Allocates nothing.
func compact(now_ms: float, kind: int = -1) -> void:
	if _count == 0:
		return
	var oldest: int = (_head - _count + _size) % _size
	var kept: int = 0
	for step: int in _count:
		var from: int = (oldest + step) % _size
		var style: int = _style[from]
		if now_ms >= 0.0 and LifeClock.age_ms(now_ms, _born[from]) >= _s_life[style]:
			continue
		if kind >= 0 and _s_kind[style] == kind:
			continue
		var to: int = (oldest + kept) % _size
		if to != from:
			_born[to] = _born[from]
			_at[to] = _at[from]
			_style[to] = style
			_frame[to] = _frame[from]
			_flip[to] = _flip[from]
			_seed[to] = _seed[from]
		kept += 1
	_count = kept
	_head = (oldest + kept) % _size


## The quads of the puffs alive at match time `now_ms`, oldest first. Allocates nothing.
func plan(now_ms: float) -> void:
	_quads = 0
	var oldest: int = _head - _count + _size
	for step: int in _count:
		var slot: int = (oldest + step) % _size
		var style: int = _style[slot]
		var span: float = _s_life[style]
		if now_ms < _born[slot]:
			continue  # Born later (a bomb's hit starts at its landing, P887): not drawn yet.
		var age: float = LifeClock.age_ms(now_ms, _born[slot])
		if age >= span:
			continue
		var t: float = age / span
		var kind: int = _s_kind[style]
		var grow: float = lerpf(_s_from[style], _s_to[style], t)
		var anchor: Vector2 = _anchors[kind]
		var size: Vector2 = _regions[_first[kind] + _frame[slot]].size * grow
		var at: Vector2 = _at[slot] + Vector2(_s_drift[style] * t, -_s_rise[style] * t)
		var reach: float = anchor.x * grow
		var out: int = _quads * 4
		_q_rect[out] = at.x - ((size.x - reach) if _flip[slot] == 1 else reach)
		_q_rect[out + 1] = at.y - anchor.y * grow
		_q_rect[out + 2] = size.x
		_q_rect[out + 3] = size.y
		_q_kind[_quads] = kind
		_q_frame[_quads] = _frame[slot] * _anim[kind] + _anim_frame(kind, age, t, _seed[slot])
		_q_flip[_quads] = _flip[slot]
		_q_age[_quads] = t
		_q_seed[_quads] = _seed[slot]
		var hold: float = _s_hold[style]
		var fade: float = 1.0 - t
		if hold > 0.0:
			fade = clampf((span - age) / maxf(span - hold, 1.0), 0.0, 1.0)
		_q_alpha[_quads] = _s_alpha[style] * fade
		_q_tint[_quads] = _s_tint[style]
		_q_angle[_quads] = (
			Vector2(_s_drift[style], -_s_rise[style]).angle() if _s_turn[style] == 1 else NAN
		)
		_quads += 1


## The flipbook frame of a puff of `kind` at `age` ms, `t` of its life, with seed `look`: 0 for a
## kind of one frame; once over the life, clamped at the last frame; or looped from its phase.
func _anim_frame(kind: int, age: float, t: float, look: int) -> int:
	var frames: int = _anim[kind]
	if frames <= 1:
		return 0
	if _loop[kind] == 0 or _anim_ms[kind] <= 0.0:
		return FxRegions.once_frame(t, frames)
	return (floori(age / _anim_ms[kind]) + LifeClock.pick(look, PHASE_SALT, frames)) % frames


## Paints the quads of the plan whose sprite is drawn in pass `pass_of` into `item` from `atlas`,
## so the owner can paint every glow before every cloud and every cloud before every flame.
func draw(item: CanvasItem, atlas: Texture2D, pass_of: int) -> void:
	_draws += 1
	_stamp[pass_of] = _draws
	var mirrored: bool = false
	var painted: int = 0
	for index: int in _quads:
		if _pass[_q_kind[index]] != pass_of or (_coded[_q_kind[index]] != 0 and not use_sprites):
			continue
		var rect: Rect2 = quad_rect(index)
		var tint: Color = _q_tint[index]
		var color: Color = Color(tint.r, tint.g, tint.b, _q_alpha[index])
		var region: Rect2 = _regions[_first[_q_kind[index]] + _q_frame[index]]
		painted += 1
		if _q_flip[index] == 1:  # About the vertical edge of its box: the right edge is the origin.
			item.draw_set_transform(Vector2(rect.end.x, rect.position.y), 0.0, Vector2(-1.0, 1.0))
			item.draw_texture_rect_region(atlas, Rect2(Vector2.ZERO, rect.size), region, color)
			mirrored = true
		else:
			if mirrored:
				item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				mirrored = false
			item.draw_texture_rect_region(atlas, rect, region, color)
	if mirrored:
		item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_drawn[pass_of] = painted


## Paints the coded quads of the plan into `item` (the host's FxUber, its shader material on), the
## glow first, then the flames and jets: each is the UV cell's region with the vertex colour
## `FxShade.encode(mode, age, seed, alpha)`. Nothing under `use_sprites`. Allocates nothing.
func draw_coded(item: CanvasItem, atlas: Texture2D) -> void:
	_drawn_coded = 0
	if use_sprites:
		return
	for sweep: int in 2:  # 0: the glow, 1: the flames and jets.
		for index: int in _quads:
			var mode: int = _coded[_q_kind[index]]
			if mode == 0 or (mode in GLOWS) != (sweep == 0):
				continue
			_drawn_coded += 1
			var code: Color = FxShade.encode(
				mode, _q_age[index], _q_seed[index] & 255, _q_alpha[index]
			)
			if mode == FxShade.Mode.JET and not is_nan(_q_angle[index]):  # Turned: base on its point.
				var turned: Rect2 = coded_rect(index)
				item.draw_set_transform(
					Vector2(turned.position.x, turned.get_center().y), _q_angle[index], Vector2.ONE
				)
				item.draw_texture_rect_region(
					atlas, Rect2(Vector2(0.0, -turned.size.y * 0.5), turned.size), _uv, code
				)
				item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif mode == FxShade.Mode.JET and _q_flip[index] == 1:  # Lies leftwards: base at the right.
				var rect: Rect2 = coded_rect(index)
				item.draw_set_transform(
					Vector2(rect.end.x, rect.position.y), 0.0, Vector2(-1.0, 1.0)
				)
				item.draw_texture_rect_region(atlas, Rect2(Vector2.ZERO, rect.size), _uv, code)
				item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				item.draw_texture_rect_region(atlas, coded_rect(index), _uv, code)


## The box of coded quad `index`: the plan's box cut at the sprite's anchor, so the flame's base
## edge (the bottom, or for a jet the left, right when mirrored) lies on the puff's point.
func coded_rect(index: int) -> Rect2:
	var rect: Rect2 = quad_rect(index)
	var kind: int = _q_kind[index]
	var sprite: Vector2 = _regions[_first[kind]].size
	if _coded[kind] == FxShade.Mode.FLAME:
		rect.size.y *= _anchors[kind].y / sprite.y
	elif _coded[kind] == FxShade.Mode.JET:
		var reach: float = rect.size.x * _anchors[kind].x / sprite.x
		rect.size.x -= reach
		if _q_flip[index] == 0:
			rect.position.x += reach
	return rect


## Where coded quad `index` stands on its point: the middle of its base edge.
func quad_base(index: int) -> Vector2:
	var rect: Rect2 = coded_rect(index)
	if _coded[_q_kind[index]] == FxShade.Mode.FLAME:
		return Vector2(rect.get_center().x, rect.end.y)
	if _coded[_q_kind[index]] == FxShade.Mode.JET:
		return Vector2(rect.end.x if _q_flip[index] == 1 else rect.position.x, rect.get_center().y)
	return rect.get_center()


## Quads the last `draw_coded` painted.
func drawn_coded() -> int:
	return _drawn_coded


## The shader mode of kind `kind`, 0 for a sprite.
func coded_mode(kind: int) -> int:
	return _coded[kind]


## The puffs in the ring (alive, or not yet compacted away).
func count() -> int:
	return _count


## The slots of the ring: `add` past them overwrites the oldest puff.
func capacity() -> int:
	return _size


## Quads of the last plan, and quad `index`: its box in world px, sprite kind, frame, mirroring
## and alpha.
func quad_count() -> int:
	return _quads


func quad_rect(index: int) -> Rect2:
	var at: int = index * 4
	return Rect2(_q_rect[at], _q_rect[at + 1], _q_rect[at + 2], _q_rect[at + 3])


## The page region quad `index` is drawn from.
func quad_region(index: int) -> Rect2:
	return _regions[_first[_q_kind[index]] + _q_frame[index]]


func quad_kind(index: int) -> int:
	return _q_kind[index]


## Quads the last `draw` of pass `pass_of` painted.
func drawn(pass_of: int) -> int:
	return _drawn[pass_of]


## The number of the last `draw` of pass `pass_of`, counted over all rings: a lower one ran first.
func drawn_at(pass_of: int) -> int:
	return _stamp[pass_of]


func quad_flipped(index: int) -> bool:
	return _q_flip[index] == 1


func quad_alpha(index: int) -> float:
	return _q_alpha[index]


## A turned jet's heading in radians (`set_turn`); NAN for any other quad.
func quad_angle(index: int) -> float:
	return _q_angle[index]


## The colour quad `index` is drawn with: its style's tint, its alpha.
func quad_color(index: int) -> Color:
	var tint: Color = _q_tint[index]
	return Color(tint.r, tint.g, tint.b, _q_alpha[index])


## The frame of quad `index`: its region after the kind's first (look x frames + flipbook frame).
func quad_frame(index: int) -> int:
	return _q_frame[index]


## How far through its life quad `index` is (0 to 1), and the seed (the look) its puff was given:
## for a shader's vertex colour (P770).
func quad_age(index: int) -> float:
	return _q_age[index]


func quad_seed(index: int) -> int:
	return _q_seed[index]


## Puff number `index`, oldest first: where and when it was born (match ms) and its style.
func puff_at(index: int) -> Vector2:
	return _at[_slot(index)]


func puff_born(index: int) -> float:
	return _born[_slot(index)]


func puff_style(index: int) -> int:
	return _style[_slot(index)]


func _slot(index: int) -> int:
	return (_head - _count + _size + index) % _size
