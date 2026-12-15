class_name GroundMarks
extends Node2D
## A pooled ring of marks on the ground (P753, ADR 0059 section 6): the shells' scorches and the
## bombs' craters of `DecalLayer`, regions of the baked crater sheet (`CraterRegions`), at most
## `slots` marks in packed arrays made once, the first time a mark comes, so a match makes nothing
## per shot. A mark is drawn with its region's anchor on its ground point at the scale of its ground
## radius (`DecalLayer.crater_sprite`'s rule). A flat ring draws every mark in its own `_draw`, one
## canvas item and so one draw call whatever the alphas: the Compatibility renderer breaks a batch
## of sprites at every change of modulate, and the fade gives the marks several (48 scorch sprites
## took about 10 calls, P780). A ring that is y-sorted in the world (`y_sort_enabled`, a mark on a
## plateau, ADR 0055 section 9) keeps one `Sprite2D` child per slot instead, so each mark sorts with
## the world's objects, its sort point `key` px lower.
##
## A mark may be added before it is born (a bomb's crater at its landing): it waits in a queue of as
## many entries as the ring has slots and takes its slot only at its birth (`follow`), so the crater
## it replaces stays until then. The marks fade by rank: the newest `slots - fade_marks` are drawn
## whole and each older one 1 / (`fade_marks` + 1) fainter than the next, so the oldest is at
## 1 / (`fade_marks` + 1) when the next mark takes its slot, whatever the rate of fire. Time is
## match time, ms (`follow`), so a pause holds everything.

var texture: Texture2D = null  ## The crater sheet; without one `add` draws nothing.
var _fade_marks: int = 1
var _serial: int = 0  ## The serial the next placed mark gets: its rank is `_serial - 1 - own`.
var _head: int = 0  ## The slot the next mark takes: the oldest once the ring is full.
var _count: int = 0
var _order: PackedInt64Array = PackedInt64Array()  ## Per slot, the mark's serial.
var _alpha: PackedFloat64Array = PackedFloat64Array()  ## The alpha each mark was last given.
var _rect: PackedVector2Array = PackedVector2Array()  ## Per slot, the drawn rect: position, size.
var _region: PackedVector2Array = PackedVector2Array()  ## Per slot, the region: position, size.
## The queue of marks not yet born: region, ground point, radius, birth and sort key.
var _wait_id: Array[StringName] = []
var _wait_at: PackedVector2Array = PackedVector2Array()
var _wait_radius: PackedInt32Array = PackedInt32Array()
var _wait_born: PackedInt64Array = PackedInt64Array()
var _wait_key: PackedFloat32Array = PackedFloat32Array()
var _wait_head: int = 0
var _waiting: int = 0


## Queues the mark of region `id` (`CraterRegions`) with its ground point on the world px `at`, a
## ground circle of radius `radius_milli` and sort key `key`, born at match time `born_ms`, for a
## ring of `slots` whose oldest `fade_marks` fade. A full queue drops its oldest entry. Nothing
## without a texture or a slot.
func add(
	id: StringName,
	at: Vector2,
	radius_milli: int,
	born_ms: int,
	slots: int,
	fade_marks: int,
	key: float = 0.0
) -> void:
	if texture == null or slots < 1:
		return
	if _order.size() != slots:
		_make(slots)
	_fade_marks = clampi(fade_marks, 1, slots)
	if _waiting == slots:  # Full: the oldest waiting mark is dropped.
		_wait_head = (_wait_head + 1) % slots
		_waiting -= 1
	var entry: int = (_wait_head + _waiting) % slots
	_wait_id[entry] = id
	_wait_at[entry] = at
	_wait_radius[entry] = radius_milli
	_wait_born[entry] = born_ms
	_wait_key[entry] = key
	_waiting += 1


## Places the queued marks born by match time `now_ms`, in their order, and sets every alpha.
func follow(now_ms: int) -> void:
	while _waiting > 0 and _wait_born[_wait_head] <= now_ms:
		_place(_wait_head)
		_wait_head = (_wait_head + 1) % _order.size()
		_waiting -= 1
	var changed: bool = false
	for slot: int in _count:
		var alpha: float = alpha_of(slot)
		if alpha == _alpha[slot]:
			continue
		_alpha[slot] = alpha
		changed = true
		if y_sort_enabled:
			var sprite: Sprite2D = get_child(slot) as Sprite2D
			sprite.visible = alpha > 0.0
			sprite.modulate.a = alpha
	if changed and not y_sort_enabled:
		queue_redraw()


## The alpha of the placed mark in `slot` by its rank (0 the newest): 1 for the newest
## `slots - fade_marks`, then (`slots` - rank) / (`fade_marks` + 1); 0 for an empty slot.
func alpha_of(slot: int) -> float:
	if slot >= _count:
		return 0.0
	var rank: int = _serial - 1 - _order[slot]
	return clampf(float(_order.size() - rank) / float(_fade_marks + 1), 0.0, 1.0)


## The marks placed in the ring, at most its slots.
func count() -> int:
	return _count


## The marks queued and not yet born.
func waiting() -> int:
	return _waiting


## The ring's slots: 0 until the first mark.
func slots() -> int:
	return _order.size()


## The slot the next placed mark takes.
func head() -> int:
	return _head


## The rect the placed mark in `slot` is drawn into (local px), its region on the sheet and
## whether it shows; for tests and the shots.
func mark_rect(slot: int) -> Rect2:
	return Rect2(_rect[slot * 2], _rect[slot * 2 + 1])


func mark_region(slot: int) -> Rect2:
	return Rect2(_region[slot * 2], _region[slot * 2 + 1])


func shown(slot: int) -> bool:
	return slot < _count and _alpha[slot] > 0.0


## The sprite of `slot` in a y-sorted ring (null in a flat one, which has none).
func sprite(slot: int) -> Sprite2D:
	return get_child(slot) as Sprite2D if y_sort_enabled else null


## Forgets every mark (a new match); the sprites stay for the next.
func clear() -> void:
	_alpha.fill(-1.0)
	_head = 0
	_count = 0
	_serial = 0
	_wait_head = 0
	_waiting = 0
	for child: Node in get_children():
		(child as Sprite2D).visible = false
	queue_redraw()


func _draw() -> void:
	if y_sort_enabled or texture == null:
		return
	for slot: int in _count:
		if _alpha[slot] > 0.0:
			draw_texture_rect_region(
				texture, mark_rect(slot), mark_region(slot), Color(1.0, 1.0, 1.0, _alpha[slot])
			)


func _place(entry: int) -> void:
	var slot: int = _head
	_head = (slot + 1) % _order.size()
	_count = mini(_count + 1, _order.size())
	_order[slot] = _serial
	_serial += 1
	var id: StringName = _wait_id[entry]
	var scale_by: float = CraterRegions.draw_scale(id, _wait_radius[entry])
	var region: Rect2 = Rect2(CraterRegions.region(id))
	_region[slot * 2] = region.position
	_region[slot * 2 + 1] = region.size
	_rect[slot * 2] = _wait_at[entry] - CraterRegions.anchor(id) * scale_by
	_rect[slot * 2 + 1] = region.size * scale_by
	_alpha[slot] = -1.0  # `follow` sets it, and draws, this frame.
	if not y_sort_enabled:
		return
	var key: float = _wait_key[entry]
	var sprite: Sprite2D = get_child(slot) as Sprite2D
	sprite.texture = texture
	sprite.region_rect = region
	sprite.offset = -CraterRegions.anchor(id) - Vector2(0.0, key / scale_by)
	sprite.position = _wait_at[entry] + Vector2(0.0, key)
	sprite.scale = Vector2.ONE * scale_by


func _make(slots: int) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_order.resize(slots)
	_alpha.resize(slots)
	_wait_id.resize(slots)
	_wait_at.resize(slots)
	_wait_radius.resize(slots)
	_wait_born.resize(slots)
	_wait_key.resize(slots)
	_rect.resize(slots * 2)
	_region.resize(slots * 2)
	for slot: int in slots if y_sort_enabled else 0:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.region_enabled = true
		sprite.centered = false
		sprite.visible = false
		add_child(sprite)
	clear()
