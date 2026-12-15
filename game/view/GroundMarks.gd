class_name GroundMarks
extends Node2D
## A pooled ring of marks on the ground (P753, ADR 0059 section 6): the shells' scorches and the
## bombs' craters of `DecalLayer`, regions of the baked crater sheet (`CraterRegions`). The ring
## holds at most `slots` marks as that many `Sprite2D` children made once, the first time a mark
## comes, so a match makes no node per shot. A mark is drawn with its region's anchor on its ground
## point at the scale of its ground radius (`DecalLayer.crater_sprite`'s rule) and may be born
## later than it is added (a bomb's crater at its landing): it is hidden until then. When the ring
## is full its oldest mark fades out over `fade_ms` from the newest mark's birth, and the next mark
## takes its place. Time is match time, ms (`follow`), so a pause freezes the fade.

const FREE: int = -1  ## A slot's birth when it holds nothing.

## The crater sheet the marks are drawn from; without one `add` draws nothing.
var texture: Texture2D = null
var _born: PackedInt64Array = PackedInt64Array()
var _alpha: PackedFloat32Array = PackedFloat32Array()  ## The alpha each sprite was last given.
var _head: int = 0  ## The slot the next mark takes: the oldest once the ring is full.
var _count: int = 0
var _newest_ms: int = 0  ## The birth of the newest mark: the oldest's fade starts there.
var _fade_ms: int = 1


## Adds the mark of region `id` (`CraterRegions`) with its ground point on the world px `at` and
## a ground circle of radius `radius_milli`, born at match time `born_ms`, in a ring of `slots`
## that fades its oldest over `fade_ms`. Nothing without a texture or a slot.
func add(
	id: StringName, at: Vector2, radius_milli: int, born_ms: int, slots: int, fade_ms: int
) -> void:
	if texture == null or slots < 1:
		return
	if _born.size() != slots:
		_make(slots)
	_fade_ms = maxi(fade_ms, 1)
	var slot: int = _head
	_head = (slot + 1) % slots
	_count = mini(_count + 1, slots)
	_born[slot] = born_ms
	_newest_ms = maxi(_newest_ms, born_ms)
	var sprite: Sprite2D = get_child(slot) as Sprite2D
	sprite.texture = texture
	sprite.region_rect = Rect2(CraterRegions.region(id))
	sprite.offset = -CraterRegions.anchor(id)
	sprite.position = at
	sprite.scale = Vector2.ONE * CraterRegions.draw_scale(id, radius_milli)
	sprite.visible = false
	_alpha[slot] = -1.0  # `follow` shows it at its birth.


## Shows the marks born by match time `now_ms` and fades the oldest of a full ring.
func follow(now_ms: int) -> void:
	for slot: int in _born.size():
		if _born[slot] == FREE:
			continue
		var alpha: float = alpha_at(slot, now_ms)
		if alpha == _alpha[slot]:
			continue
		_alpha[slot] = alpha
		var sprite: Sprite2D = get_child(slot) as Sprite2D
		sprite.visible = alpha > 0.0
		sprite.modulate.a = alpha


## The alpha of the mark in `slot` at `now_ms`: 0 before its birth, 1 after, and for the oldest of a
## full ring 1 - (now - the newest's birth) / `fade_ms`, down to 0.
func alpha_at(slot: int, now_ms: int) -> float:
	if _born[slot] == FREE or now_ms < _born[slot]:
		return 0.0
	if _count < _born.size() or slot != _head:
		return 1.0
	return clampf(1.0 - float(now_ms - _newest_ms) / float(_fade_ms), 0.0, 1.0)


## The marks the ring holds (born or not yet), at most its slots.
func count() -> int:
	return _count


## The ring's slots: 0 until the first mark.
func slots() -> int:
	return _born.size()


## The sprite of `slot`, for tests and the shots.
func sprite(slot: int) -> Sprite2D:
	return get_child(slot) as Sprite2D


## Forgets every mark (a new match); the sprites stay for the next.
func clear() -> void:
	_born.fill(FREE)
	_alpha.fill(-1.0)
	_head = 0
	_count = 0
	_newest_ms = 0
	for child: Node in get_children():
		(child as Sprite2D).visible = false


func _make(slots: int) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_born.resize(slots)
	_alpha.resize(slots)
	for slot: int in slots:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.region_enabled = true
		sprite.centered = false
		sprite.visible = false
		add_child(sprite)
	clear()
