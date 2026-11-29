class_name MissionProgress
extends RefCounted
## The `missions` save section (ADR 0056 section 13, the pattern of `CareerStats`): per mission the
## best stars, the fastest win, whether the first win paid and how many stars paid, plus the side
## the Missions screen opens on. Owned by `Progression`; `format` versions the section, no save
## version bump. Ints clamped on read, a malformed entry dropped through `warn`, unknown keys
## carried through a write. A save from before missions has no section: it reads as nothing played.
## Meta only, never sim.

const SECTION: StringName = &"missions"
const FORMAT: int = 1
const KEYS: Array[String] = ["format", "stars", "best_ticks", "paid", "stars_paid", "last_side"]
## The side the Missions screen opens on before any is saved (the tutorial's side).
const DEFAULT_SIDE: StringName = &"fossil"

var format: int = FORMAT
var stars: Dictionary = {}  # String mission id -> int best stars 1-3 (only won missions)
var best_ticks: Dictionary = {}  # String mission id -> int fastest win in ticks
var paid: PackedStringArray = PackedStringArray()  # Mission ids whose first win paid its XP
var stars_paid: Dictionary = {}  # String mission id -> int stars already paid, 0-3
## A `MissionDef.SIDES` id, or "" when none is saved.
var last_side: String = ""

var _extra: Dictionary = {}


## The section as saved. With no valid `format` (no section yet: a save from before missions),
## nothing is played; unknown keys are still carried.
static func read(raw: Dictionary, warn: Callable) -> MissionProgress:
	var progress: MissionProgress = MissionProgress.new()
	for key: Variant in raw:
		if not KEYS.has(str(key)):
			progress._extra[key] = raw[key]
	if not raw.get("format") is int or int(raw["format"]) < 1:
		return progress
	progress.format = int(raw["format"])
	progress.stars = _read_map(raw.get("stars", {}), 1, MissionDef.MAX_STARS, warn)
	progress.best_ticks = _read_map(raw.get("best_ticks", {}), 1, MatchSetup.LIMIT, warn)
	progress.stars_paid = _read_map(raw.get("stars_paid", {}), 0, MissionDef.MAX_STARS, warn)
	var ids: Variant = raw.get("paid", [])
	for id: Variant in ids if ids is Array or ids is PackedStringArray else []:
		if id is String and CareerStats.valid_id(id) and not progress.paid.has(id):
			progress.paid.append(id)
		else:
			warn.call("MissionProgress: dropped a malformed paid id")
	var side: Variant = raw.get("last_side", "")
	if side is String and MissionDef.SIDES.has(StringName(side)):
		progress.last_side = side
	elif not (side is String and (side as String).is_empty()):
		warn.call("MissionProgress: dropped an unknown last_side")
	return progress


## id -> int in [low, high]; a bad id or a non-int dropped, an int out of range clamped.
static func _read_map(value: Variant, low: int, high: int, warn: Callable) -> Dictionary:
	var result: Dictionary = {}
	for id: Variant in value if value is Dictionary else {}:
		var number: Variant = (value as Dictionary)[id]
		if id is String and CareerStats.valid_id(id) and number is int:
			result[id] = clampi(number, low, high)
		else:
			warn.call("MissionProgress: dropped a malformed entry")
	return result


func stars_of(id: StringName) -> int:
	return int(stars.get(String(id), 0))


func is_won(id: StringName) -> bool:
	return stars_of(id) > 0


## The fastest win in ticks; 0 = not won.
func best_ticks_of(id: StringName) -> int:
	return int(best_ticks.get(String(id), 0))


## Records a win with `earned` stars (1-3) in `ticks` and returns the XP it pays (ADR 0056 section
## 13): `mission_xp` for the first win, `star_xp` for each star above the ones already paid. A
## replay that earns no new star pays 0. Keeps the best stars and the fastest time.
func record_win(id: StringName, earned: int, ticks: int, mission_xp: int, star_xp: int) -> int:
	var key: String = String(id)
	var count: int = clampi(earned, 1, MissionDef.MAX_STARS)
	var xp: int = 0
	if not paid.has(key):
		paid.append(key)
		xp += mission_xp
	var already: int = int(stars_paid.get(key, 0))
	if count > already:
		xp += (count - already) * star_xp
		stars_paid[key] = count
	stars[key] = maxi(stars_of(id), count)
	var win_ticks: int = clampi(ticks, 1, MatchSetup.LIMIT)
	var best: int = best_ticks_of(id)
	best_ticks[key] = win_ticks if best == 0 else mini(best, win_ticks)
	return xp


## Best stars summed over `ids` (a catalog's missions; an id the catalog no longer lists does not
## count).
func total_stars(ids: Array[StringName]) -> int:
	var total: int = 0
	for id: StringName in ids:
		total += stars_of(id)
	return total


## The side the Missions screen opens on.
func side() -> StringName:
	return StringName(last_side) if last_side != "" else DEFAULT_SIDE


## The section to save: the unknown keys first, then this build's own.
func to_section() -> Dictionary:
	var section: Dictionary = _extra.duplicate(true)
	section["format"] = format
	section["stars"] = stars.duplicate(true)
	section["best_ticks"] = best_ticks.duplicate(true)
	section["paid"] = paid.duplicate()
	section["stars_paid"] = stars_paid.duplicate(true)
	section["last_side"] = last_side
	return section
