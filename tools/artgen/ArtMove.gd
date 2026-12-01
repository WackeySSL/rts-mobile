class_name ArtMove
extends RefCounted
## One move of a pose group (ADR 0027 section 4), parsed from one line of an `ArtModel`'s `poses`:
##
##   <part> <frame> <group> shift <dx> <dy> <dz>
##   <part> <frame> <group> turn <axis> <degrees> <px> <py> <pz>
##   <part> <frame> <group> stretch <axis> <factor> <px> <py> <pz>
##   <part> <frame> <group> hide
##   <part> <frame> <group> char <percent>
##   <part> <frame> <group> blow <percent>
##
## `part` is `walk`, `idle`, `brace`, `anim`, `door` or `door_e`, or a damage pose of a building,
## `dmg1` or `dmg2` (ADR 0028 section 3; their one frame is 0), `frame` counts from 0, `group` is
## what the primitives carry in `group=`. `shift` moves the group by (dx, dy, dz) tiles. `turn`
## turns it by
## `degrees` about the line that runs along `axis` (x, y or z) through the pivot (px, py, pz), in
## the model's frame and before the hull's yaw. The sense is the hull's own: a positive turn about
## z takes x towards y, about x takes y towards z, about y takes z towards x. So a positive turn
## about y swings a point below its pivot towards -x, backwards from a unit that faces +x.
## `stretch` scales the group by `factor` (above 0) along `axis` about the plane through the pivot
## (a jack that reaches the ground, a beam that runs out; the faces keep their normals, P864). A
## group's moves apply in the order of their lines, each to the result of the one before; a pivot
## is a point of the model's frame, it does not follow an earlier move. `hide`, `char` and `blow`
## are for the damage poses (`dmg1`, `dmg2`), and `hide` also for a door's frames (ADR 0060
## section 8, P799: the rows of the opening not open yet): the group is not drawn, or its face
## colours are mixed `percent` of the way (0 to 100) towards the palette's char colour (a team
## face may be charred only to a result outside its key band, `ArtModel`); `blow` turns the first
## `percent` of the group's intact `glass` primitives (a group with none is refused), in the hash
## order, into `hole`
## (ADR 0029 section 5).

const KINDS: Array[StringName] = [&"shift", &"turn", &"stretch", &"hide", &"char", &"blow"]
## The words of a line by kind.
const WORDS: Dictionary[StringName, int] = {
	&"turn": 9, &"stretch": 9, &"shift": 7, &"hide": 4, &"char": 5, &"blow": 5
}
## The kinds only a damage pose may use.
const DAMAGE_KINDS: Array[StringName] = [&"hide", &"char", &"blow"]

var part: StringName = &""
var line: String = ""  ## What it was parsed from.
var kind: StringName = &"shift"
var frame: int = 0
var group: StringName = &""
var shift: Vector3 = Vector3.ZERO
var axis: int = -1  ## 0, 1 or 2 for a turn about x, y or z; -1 for a shift.
var degrees: float = 0.0
var factor: float = 1.0  ## For `stretch`.
var pivot: Vector3 = Vector3.ZERO
var char_percent: float = 0.0  ## For `char`.
var blow_percent: float = 0.0  ## For `blow`.


## The move of a line, or null when the line is not one (a wrong word count, an unknown part or
## kind, a frame that is not a whole number from 0, a group that is not a name, a number that is
## not one).
static func parse(line: String) -> ArtMove:
	var words: PackedStringArray = line.split(" ", false)
	if words.size() < 4 or StringName(words[3]) not in KINDS:
		return null
	var turning: bool = words[3] in ["turn", "stretch"]
	var kind: StringName = StringName(words[3])
	var size: int = WORDS[kind]
	var damage_part: bool = StringName(words[0]) in ArtModel.DAMAGE_PARTS
	if words.size() != size or not (damage_part or StringName(words[0]) in ArtModel.POSE_PARTS):
		return null
	var door_hide: bool = kind == &"hide" and StringName(words[0]) in ArtPrim.DOORS
	if kind in DAMAGE_KINDS and not damage_part and not door_hide:
		return null
	if not words[1].is_valid_int() or words[1].to_int() < 0:
		return null
	if not words[2].is_valid_identifier():
		return null
	var nums: PackedFloat64Array = PackedFloat64Array()
	for i: int in range(5 if turning else 4, words.size()):
		if not words[i].is_valid_float():
			return null
		nums.append(words[i].to_float())
	var move: ArtMove = ArtMove.new()
	move.line = line
	move.part = StringName(words[0])
	move.frame = words[1].to_int()
	move.group = StringName(words[2])
	move.kind = kind
	if kind == &"hide":
		return move
	if kind in [&"char", &"blow"]:
		move.char_percent = nums[0] if kind != &"blow" else 0.0
		move.blow_percent = nums[0] if kind == &"blow" else 0.0
		return move if nums[0] >= 0.0 and nums[0] <= 100.0 else null
	if not turning:
		move.shift = Vector3(nums[0], nums[1], nums[2])
		return move
	move.axis = ArtPrim.AXES.find(words[4])
	if words[4].length() != 1 or move.axis < 0:
		return null
	if kind == &"stretch":
		move.factor = words[5].to_float()
		move.pivot = Vector3(nums[1], nums[2], nums[3])
		return move if move.factor > 0.0 else null
	move.degrees = words[5].to_float()
	move.pivot = Vector3(nums[1], nums[2], nums[3])
	return move


## The hull direction (`d<NN>`) of a model's `brace` pose, from its `brace heading <d>` line in
## `poses`; -1 when it has no such line or the word is not a whole number.
static func brace_heading(poses: PackedStringArray) -> int:
	for line: String in poses:
		var words: PackedStringArray = line.split(" ", false)
		if words.size() == 3 and words[0] == "brace" and words[1] == "heading":
			return words[2].to_int() if words[2].is_valid_int() else -1
	return -1


## A turn of `degrees` about the line along `axis` (0, 1 or 2) through `pivot`, made in code: what
## a `petals` plate is placed by (ADR 0029 section 5).
static func turned(axis: int, degrees: float, pivot: Vector3) -> ArtMove:
	var move: ArtMove = ArtMove.new()
	move.kind = &"turn"
	move.axis = axis
	move.degrees = degrees
	move.pivot = pivot
	return move


## `point` after the move.
func place(point: Vector3) -> Vector3:
	if kind == &"turn":
		return pivot + spin(point - pivot)
	if kind == &"stretch":
		var out: Vector3 = point
		out[axis] = pivot[axis] + (point[axis] - pivot[axis]) * factor
		return out
	return point + shift


## `direction` turned by the move (a shift leaves it): what a face's normal needs.
func spin(direction: Vector3) -> Vector3:
	if kind != &"turn":
		return direction
	var turn: Vector2 = ArtMesh.dir(degrees)
	var u: int = (axis + 1) % 3
	var v: int = (axis + 2) % 3
	var out: Vector3 = direction
	out[u] = direction[u] * turn.x - direction[v] * turn.y
	out[v] = direction[u] * turn.y + direction[v] * turn.x
	return out
