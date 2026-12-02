class_name FieldLayer
extends TileMapLayer
## The fields on the ground (ADR 0023 sections 2 and 11, ADR 0061 sections 5 and 7, STYLE.md
## "Fields", plans P116, P817 and P830), a child of the `GroundLayer`, which hands it the page. A
## field is a group of ore cells joined side to side or corner to corner (`snap.ore_cell`, fixed for
## the match), numbered by its lowest cell: the field of `MapDef.field_kinds` (plan P79). Each cell
## shows a stage tile over its `ore` ground in its own look: a FOSSIL cell (`snap.ore_kind`) in its
## field's kind, oil or gas, and a LITHIUM cell as brine. A field is one kind, the nearer seat's
## (ADR 0061 section 2, as amended 2026-12-01; `WorldLoad.derive_ore_kinds`, P825), so every field
## draws one look. The stage is full above two thirds of `ore_cell_max` (the snapshot's, the World's
## effective value), half above one third, else dry, and written only when it changes, on a new
## tick. Each field stands one prop on its cell nearest the field's middle (the lowest of equals):
## its FOSSIL prop on an oil or gas field, a brine intake on a brine field. The code still looks for
## a prop of each kind (none for a kind the field lacks), so a field that held both would get two;
## no loaded World makes one. Each prop has its cast shadow, in `Props` at z 1: all the shadows,
## then the bodies. An oil field's FOSSIL prop is a pumpjack (P830) that nods on match time
## (`animate`, `LifeClock`, so it freezes with the match) from a phase of its own, while the field's
## FOSSIL cells hold oil; it stands still when they are dry and under `life.reduced`. A gas field
## keeps the wellhead. A frame's region is written only when the frame changes.

const Z_PROPS: int = 1  ## With the decals: over the ground, under the unit shadows (2).
const STAGE_NONE: int = 255
const NO_CELL: int = -1  ## A field with no cell of a kind has no prop of it.
const PHASE_SALT: int = 830  ## `LifeClock.pick`'s salt for a pumpjack's phase.

## The kind of field number `field` (its place in `fields()`, the numbering of
## `MapDef.field_kinds`), `&"oil"` or `&"gas"`, which draws its FOSSIL cells. Unset, it is the
## map's `field_kinds` handed to `begin`, and oil past their end.
var kind_of: Callable = Callable()
## The life numbers; `res://data/life_settings.tres` when unset.
var life: LifeSettings

var _art: GroundAtlas
var _props: Node2D = Node2D.new()
var _ore_max: int = 1
var _cols: int = 1
var _kind: PackedByteArray = PackedByteArray()  ## Per ore cell: the index into KINDS.
var _stage_at: Array[Vector2i] = []  ## The tile of each kind and stage, `kind * 3 + stage`.
var _stage: PackedByteArray = PackedByteArray()  ## Per ore cell: the stage drawn or STAGE_NONE.
var _fields: Array[PackedInt32Array] = []  ## Per field: its ore indexes, the lowest first.
var _wellheads: PackedInt32Array = PackedInt32Array()  ## Per field: its wellhead's cell or NO_CELL.
var _intakes: PackedInt32Array = PackedInt32Array()  ## Per field: its intake's cell or NO_CELL.
var _map_kinds: PackedStringArray = PackedStringArray()
var _tick: int = -1
var _writes: int = 0
var _jacks: Array[Sprite2D] = []  ## The pumpjacks' bodies.
var _jack_field: PackedInt32Array = PackedInt32Array()  ## Per pumpjack: its field.
var _jack_phase: PackedInt32Array = PackedInt32Array()  ## Per pumpjack: its frame offset.
var _jack_frame: PackedInt32Array = PackedInt32Array()  ## Per pumpjack: the frame drawn.
var _jack_rects: Array[Rect2] = []  ## The frames' regions on the page.
var _has_oil: PackedByteArray = PackedByteArray()  ## Per field: 1 while a FOSSIL cell holds oil.
var _jack_writes: int = 0


func _init() -> void:
	_props.name = "Props"
	_props.z_index = Z_PROPS
	_props.z_as_relative = false
	add_child(_props)


## The stage of a cell with `amount` of at most `most`: 0 full, 1 half, 2 dry (an index into
## STAGES), by integer thirds: full above two thirds, half above one third.
static func stage_of(amount: int, most: int) -> int:
	if amount * 3 > most * 2:
		return 0
	return 1 if amount * 3 > most else 2


## Starts a match on the page `art`: the fields of `snap`, their props and every stage. `most` is
## the most a cell holds and `field_kinds` the map's look of each field's FOSSIL cells.
func begin(
	snap: MatchSnapshot,
	art: GroundAtlas,
	most: int,
	field_kinds: PackedStringArray = PackedStringArray()
) -> void:
	_art = art
	_ore_max = maxi(most, 1)
	_cols = maxi(snap.map_cols, 1)
	_map_kinds = field_kinds
	tile_set = art.tile_set
	clear()
	for prop: Node in _props.get_children():
		prop.free()
	_stage_at.clear()
	for kind: StringName in GroundAtlas.KINDS:
		for stage: StringName in GroundAtlas.STAGES:
			_stage_at.append(art.coords(StringName("%s_%s" % [kind, stage])))
	var cells: PackedInt32Array = snap.ore_cell
	var lithium: PackedByteArray = _lithium(snap)
	var brine: int = GroundAtlas.KINDS.find(GroundAtlas.BRINE)
	_kind.resize(cells.size())
	_stage.resize(cells.size())
	_stage.fill(STAGE_NONE)
	_fields = _group(cells)
	_wellheads.clear()
	_intakes.clear()
	var oil: PackedByteArray = PackedByteArray()
	for number: int in _fields.size():
		var fossil: int = _fossil_look(number, brine)
		for index: int in _fields[number]:
			_kind[index] = brine if lithium[index] == 1 else fossil
		var middle: int = _middle(cells, _fields[number])
		_wellheads.append(_nearest(cells, _fields[number], lithium, 0, middle))
		_intakes.append(_nearest(cells, _fields[number], lithium, 1, middle))
		oil.append(1 if GroundAtlas.KINDS[fossil] == &"oil" else 0)
	_jacks.clear()
	_jack_field.clear()
	_jack_phase.clear()
	_jack_frame.clear()
	_jack_rects.clear()
	for frame: int in GroundAtlas.PUMPJACK_FRAMES:
		_jack_rects.append(Rect2(art.region(GroundAtlas.pumpjack_frame(frame))))
	_stand_props(oil)
	_has_oil.resize(_fields.size())
	_has_oil.fill(1)
	_tick = -1
	update(snap)


## Brings the stage tiles up to `snap`; nothing while its tick is the one drawn.
func update(snap: MatchSnapshot) -> void:
	if snap.tick == _tick:
		return
	_tick = snap.tick
	var cells: PackedInt32Array = snap.ore_cell
	var amounts: PackedInt32Array = snap.ore_amount
	var stages: int = GroundAtlas.STAGES.size()
	for index: int in mini(cells.size(), amounts.size()):
		var stage: int = stage_of(amounts[index], _ore_max)
		if stage != _stage[index]:
			_stage[index] = stage
			set_cell(_at(cells[index]), 0, _stage_at[_kind[index] * stages + stage])
			_writes += 1
	var brine: int = GroundAtlas.KINDS.find(GroundAtlas.BRINE)
	for number: int in _fields.size():
		var left: int = 0
		for index: int in _fields[number]:
			if index < amounts.size() and _kind[index] != brine:
				left += amounts[index]
		_has_oil[number] = 1 if left > 0 else 0


## Turns the pumpjacks to the frame of match time `now_ms` (`LifeClock.ms`): each from its own
## phase, one frame every `life.pumpjack_frame_ms`. One that stands still (its field's FOSSIL cells
## dry, or `life.reduced`) keeps the frame it shows. A region is written only when its frame
## changes.
func animate(now_ms: float) -> void:
	if _jacks.is_empty():
		return
	if life == null:
		life = load("res://data/life_settings.tres") as LifeSettings
	if life.reduced:
		return
	var step: int = int(now_ms) / maxi(life.pumpjack_frame_ms, 1)
	for slot: int in _jacks.size():
		if _has_oil[_jack_field[slot]] == 0:
			continue
		var frame: int = (step + _jack_phase[slot]) % GroundAtlas.PUMPJACK_FRAMES
		if frame != _jack_frame[slot]:
			_jack_frame[slot] = frame
			_jacks[slot].region_rect = _jack_rects[frame]
			_jack_writes += 1


## Pumpjack frame regions written so far (`animate`).
func jack_write_count() -> int:
	return _jack_writes


## The frame each pumpjack shows, in the order of the oil fields.
func jack_frames() -> PackedInt32Array:
	return _jack_frame


## Stage tiles written so far: every ore cell once, then only the changes.
func write_count() -> int:
	return _writes


## Per field its ore indexes (into `ore_cell`), the lowest first, in the order of the lowest cells.
func fields() -> Array[PackedInt32Array]:
	return _fields


## The cell of each field's wellhead, in the order of `fields()`; NO_CELL for a field with no
## FOSSIL cell.
func wellhead_cells() -> PackedInt32Array:
	return _wellheads


## The cell of each field's brine intake, in the order of `fields()`; NO_CELL for a field with no
## LITHIUM cell.
func intake_cells() -> PackedInt32Array:
	return _intakes


## Per ore cell 1 for LITHIUM, else 0. A snapshot whose `ore_kind` does not cover its `ore_cell`
## (none derived, as on an open-grass map) is all FOSSIL, today's look. With `ore_mixed` 0 the kinds
## are the match's one shared kind, so a mirror match draws one look throughout.
func _lithium(snap: MatchSnapshot) -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	result.resize(snap.ore_cell.size())
	if snap.ore_kind.size() != snap.ore_cell.size():
		return result
	for index: int in result.size():
		result[index] = 1 if snap.ore_kind[index] == World.HarvestKind.LITHIUM else 0
	return result


## The index into KINDS of field `number`'s FOSSIL look: `kind_of`, else the map's `field_kinds`,
## oil past their end or for a name that is not a FOSSIL look.
func _fossil_look(number: int, brine: int) -> int:
	var name: StringName = &"oil"
	if kind_of.is_valid():
		name = kind_of.call(number)
	elif number < _map_kinds.size():
		name = StringName(_map_kinds[number])
	var found: int = GroundAtlas.KINDS.find(name)
	return found if found >= 0 and found != brine else 0


@warning_ignore("integer_division")
func _at(cell: int) -> Vector2i:
	return Vector2i(cell % _cols, cell / _cols)


## The groups of ore cells `cells` (ascending) joined side to side or corner to corner, as
## `MapDef.field_kinds` counts fields (plan P79). A group's first member is its lowest cell, and the
## groups follow in the order of their lowest cells.
func _group(cells: PackedInt32Array) -> Array[PackedInt32Array]:
	var index_of: Dictionary[int, int] = {}
	for index: int in cells.size():
		index_of[cells[index]] = index
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(cells.size())
	var groups: Array[PackedInt32Array] = []
	for first: int in cells.size():
		if seen[first] == 1:
			continue
		seen[first] = 1
		var members: PackedInt32Array = PackedInt32Array([first])
		var head: int = 0
		while head < members.size():
			var cell: int = cells[members[head]]
			var column: int = cell % _cols
			head += 1
			for across: int in range(-1, 2):
				if column + across < 0 or column + across >= _cols:  # No wrap to another row.
					continue
				for down: int in range(-1, 2):
					var next: int = index_of.get(cell + down * _cols + across, -1)
					if next >= 0 and seen[next] == 0:
						seen[next] = 1
						members.append(next)
		groups.append(members)
	return groups


## The cell of `field` (ore indexes into `cells`) nearest the mean of its cells, in integers.
func _middle(cells: PackedInt32Array, field: PackedInt32Array) -> int:
	var sum: Vector2i = Vector2i.ZERO
	for index: int in field:
		sum += _at(cells[index])
	var best: int = -1
	var best_gap: int = 0
	for index: int in field:
		var cell: int = cells[index]
		var off: Vector2i = _at(cell) * field.size() - sum
		var gap: int = off.x * off.x + off.y * off.y
		if best < 0 or gap < best_gap or (gap == best_gap and cell < best):
			best = cell
			best_gap = gap
	return best


## The cell of `field` whose `lithium` flag is `want` nearest to cell `middle` (tile distance
## squared, the lowest of equals), NO_CELL when the field has none.
func _nearest(
	cells: PackedInt32Array,
	field: PackedInt32Array,
	lithium: PackedByteArray,
	want: int,
	middle: int
) -> int:
	var best: int = NO_CELL
	var best_gap: int = 0
	for index: int in field:
		if lithium[index] != want:
			continue
		var cell: int = cells[index]
		var gap: int = (_at(cell) - _at(middle)).length_squared()
		if best == NO_CELL or gap < best_gap or (gap == best_gap and cell < best):
			best = cell
			best_gap = gap
	return best


## Stands every field's props, `oil` saying per field whose FOSSIL look is oil: all the shadows
## (the FOSSIL prop's, then the intakes'), then the bodies (a pumpjack on an oil field at its own
## phase, else the wellhead, then the intakes).
func _stand_props(oil: PackedByteArray) -> void:
	for number: int in _wellheads.size():
		if _wellheads[number] != NO_CELL:
			var jack: bool = oil[number] == 1
			var shadow: StringName = GroundAtlas.PUMPJACK_SHADOW
			_stand(shadow if jack else GroundAtlas.WELLHEAD_SHADOW, _wellheads[number])
	for cell: int in _intakes:
		if cell != NO_CELL:
			_stand(GroundAtlas.INTAKE_SHADOW, cell)
	for number: int in _wellheads.size():
		var cell: int = _wellheads[number]
		if cell == NO_CELL:
			continue
		if oil[number] == 0:
			_stand(GroundAtlas.WELLHEAD, cell)
			continue
		var phase: int = LifeClock.pick(cell, PHASE_SALT, GroundAtlas.PUMPJACK_FRAMES)
		_jacks.append(_stand(GroundAtlas.pumpjack_frame(phase), cell))
		_jack_field.append(number)
		_jack_phase.append(phase)
		_jack_frame.append(phase)
	for cell: int in _intakes:
		if cell != NO_CELL:
			_stand(GroundAtlas.INTAKE, cell)


## One sprite of `prop` hung by its anchor on the centre of `cell`.
func _stand(prop: StringName, cell: int) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = _art.texture()
	sprite.region_enabled = true
	sprite.region_rect = Rect2(_art.region(prop))
	sprite.centered = false
	sprite.offset = -GroundAtlas.ANCHORS[prop]
	sprite.position = map_to_local(_at(cell))
	_props.add_child(sprite)
	return sprite
