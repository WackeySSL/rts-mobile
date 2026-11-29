extends Node
## Commander rank and XP (ADR 0045). XP is meta state, saved in `SaveService` section `progress`:
## `xp`, `next_award_id`, the last `awards_kept` awards, the lessons paid. The rank is derived
## from XP, never stored. Missions (ADR 0056 section 13) keep their stars, times and what paid in
## section `missions` (`MissionProgress`, read through `missions`), written in the same frame as
## `progress`. Nothing is cached: every call reads the section and every change writes it back
## whole, so a SaveService reload or path switch never leaves a stale copy. When the save
## cannot take the write (read-only, refused) nothing changes and no signal fires. Phase 6 calls
## `apply_bonus` only from its reward callback. Integer arithmetic only. No class_name: this is an
## autoload (tests/project/test_autoloads.gd). Nothing here needs an ad: the bonus only speeds up
## what every player earns.

## XP changed (an award or a bonus). Read `xp()` and `rank()`.
signal xp_changed

const SaveServiceScript: GDScript = preload("res://game/meta/save_service.gd")
const SECTION: StringName = &"progress"
const DEF_PATH: String = "res://data/meta/progression.tres"
const TUTORIAL_SECTION: StringName = &"tutorial"
## A unit, not a balance number: `level_percent` is in percent.
const PERCENT: int = 100
const SECONDS_PER_MINUTE: int = 60

## A test seam like SaveService's: where errors go instead of push_error.
var error_sink: Callable = Callable()
## The missions' stars, unlocks and last side (ADR 0056 section 13); null until `bind` succeeds.
var missions: MissionBook = null

var _def: ProgressionDef = null
var _save: SaveServiceScript = null
var _live: Dictionary = {}  # String id -> WeakRef of the XpAward handed out
var _catalog: TrophyCatalog = null
var _missions: MissionCatalog = null


func _ready() -> void:
	bind(SaveService, null)


## Uses `save` (the autoload by default; a test's own instance), the tuning from `def` (null:
## `DEF_PATH`), the trophies from `catalog` and the missions from `mission_catalog` (null: the
## shipped ones). False, with an error and no change, when the tuning is unusable. An unusable
## catalog is reported and leaves trophies (or missions) off; it never blocks a skirmish award.
func bind(
	save: SaveServiceScript,
	def: ProgressionDef,
	catalog: TrophyCatalog = null,
	mission_catalog: MissionCatalog = null
) -> bool:
	var candidate: ProgressionDef = def if def != null else (load(DEF_PATH) as ProgressionDef)
	var problem: String = _def_problem(candidate)
	if problem != "":
		_report_error("Progression: unusable ProgressionDef: %s" % problem)
		return false
	_save = save
	_def = candidate
	_live = {}
	_catalog = catalog if catalog != null else TrophyCatalog.load_default()
	var catalog_problem: String = "not loadable" if _catalog == null else _catalog.problem()
	if catalog_problem != "":
		_report_error("Progression: unusable TrophyCatalog: %s; no trophies" % catalog_problem)
		_catalog = null
	_missions = mission_catalog if mission_catalog != null else MissionCatalog.load_default()
	var missions_problem: String = "not loadable" if _missions == null else _missions.problem()
	if missions_problem != "":
		_report_error("Progression: unusable MissionCatalog: %s; no missions" % missions_problem)
		_missions = null
	missions = MissionBook.new(save, _missions, _report_warning)
	return true


func xp() -> int:
	return int(_read().get("xp", 0)) if _def != null else 0


## Rank 1 up, from XP.
func rank() -> int:
	if _def == null:
		return 1
	var total: int = xp()
	var found: int = 1
	for index: int in range(_def.rank_xp.size()):
		if total >= _def.rank_xp[index]:
			found = index + 1
	return found


func max_rank() -> int:
	return _def.rank_xp.size() if _def != null else 1


func title(rank_number: int) -> String:
	if _def == null:
		return ""
	return _def.rank_titles[clampi(rank_number, 1, max_rank()) - 1]


## XP the current rank starts at and the next one needs (equal at the top rank).
func rank_floor_xp() -> int:
	return _def.rank_xp[rank() - 1] if _def != null else 0


func next_rank_xp() -> int:
	return _def.rank_xp[mini(rank(), max_rank() - 1)] if _def != null else 0


## The rank that unlocks `kind` / `id`; 1 for what is open from the start.
func unlock_rank(kind: StringName, id: StringName) -> int:
	if _def == null:
		return 1
	for row: Dictionary in _def.unlocks:
		if row[&"kind"] == kind and row[&"id"] == id:
			return int(row[&"rank"])
	return 1


## The nearest unlock above the current rank, as its {rank, kind, id} row, or {} when none is left.
func next_unlock() -> Dictionary:
	var best: Dictionary = {}
	if _def == null:
		return best
	var current: int = rank()
	for row: Dictionary in _def.unlocks:
		var at: int = int(row[&"rank"])
		if at > current and (best.is_empty() or at < int(best[&"rank"])):
			best = row
	return best


func is_unlocked(kind: StringName, id: StringName) -> bool:
	return rank() >= unlock_rank(kind, id)


## The XP a lesson pays once (`ProgressionDef.lesson_xp`); 0 while the tuning is unusable.
func lesson_xp() -> int:
	return _def.lesson_xp if _def != null else 0


## True once the lesson has paid its XP (the `lessons` list of the progression section).
func is_lesson_paid(lesson_id: StringName) -> bool:
	return _def != null and (_read()["lessons"] as Array).has(String(lesson_id))


## One of the last awards as saved (its `bonus_applied` is current), or null.
func get_award(award_id: StringName) -> XpAward:
	if _def == null:
		return null
	for entry: Dictionary in _read()["awards"]:
		if entry["id"] == String(award_id):
			return _award_from(entry)
	return null


## Adds the XP of a finished match, of a lesson the player won (once per lesson) or of a mission
## win (`_award_mission`). Null for no award: an abandoned match, an unknown outcome or level, a
## lesson that was not won or is already paid, a mission that was not won or is unknown, or a save
## that cannot take the write (then nothing changes).
func award_match(summary: MatchSummary) -> XpAward:
	if _def == null or not _writable():
		return null
	var section: Dictionary = _read()
	var career: CareerStats = _read_career(section["next_award_id"])
	var award: XpAward = XpAward.new()
	if summary.mission_id != &"":
		return _award_mission(summary, section, career)
	if summary.lesson_id != &"":
		# ADR 0045 is silent on a lost lesson: a lesson pays on completion (a win) only.
		var lessons: Array = section["lessons"]
		if summary.outcome != MatchSummary.OUTCOME_WIN or lessons.has(String(summary.lesson_id)):
			return null
		lessons.append(String(summary.lesson_id))
		award.base_xp = _def.lesson_xp
	else:
		award.base_xp = _skirmish_xp(summary)
		if award.base_xp < 0:
			return null
		_open_award(section, award)
		career.record(summary, _report_warning)
	section["xp"] += award.base_xp
	# Progress first: a refused write leaves nothing half changed. Both sections flush together.
	if not _write(section):
		return null
	_record_trophies(career, award, summary)
	if award.id != &"":
		_live[String(award.id)] = weakref(award)
	xp_changed.emit()
	return award


## Trophies that saved state now earns (the lessons done, the counters, the wins grid), stamped
## into `career` and returned in catalog order. The Rank screen calls it each time it opens; it
## stamps what the back-fill made due. Writes only when something is new, and not at all on a
## read-only save.
func refresh_trophies() -> Array[StringName]:
	var none: Array[StringName] = []
	if _def == null or _catalog == null or not _writable():
		return none
	var career: CareerStats = _read_career(_read()["next_award_id"])
	var found: Array[StringName] = TrophyRules.newly_earned(
		_catalog, career, _lessons_done(), null, _read_missions(), _missions
	)
	if found.is_empty() or not _stamp(career, found):
		return none
	return found


## The shipped trophies, or null when the catalog was unusable.
func trophy_catalog() -> TrophyCatalog:
	return _catalog


func is_earned(id: StringName) -> bool:
	return _def != null and _read_career(_read()["next_award_id"]).has_earned(id)


## Earned trophies that the catalog lists.
func earned_count() -> int:
	if _def == null or _catalog == null:
		return 0
	var career: CareerStats = _read_career(_read()["next_award_id"])
	var total: int = 0
	for id: StringName in _catalog.ids():
		total += 1 if career.has_earned(id) else 0
	return total


## A copy of the career section as it would be saved (the back-fill when none is saved yet).
func career() -> Dictionary:
	return _read_career(_read()["next_award_id"]).to_section() if _def != null else {}


## Adds `base_xp * (multiplier - 1)` once for one of the last awards and marks it applied (also
## on the XpAward the caller holds, and in `get_award`). False, with nothing changed, for an
## unknown, old or lesson id, a second call, a multiplier below `min_bonus_multiplier`, or a save
## that cannot take the write.
func apply_bonus(award_id: StringName, multiplier: int) -> bool:
	if _def == null or award_id == &"" or multiplier < _def.min_bonus_multiplier:
		return false
	if not _writable():
		return false
	var section: Dictionary = _read()
	for entry: Dictionary in section["awards"]:
		if entry["id"] != String(award_id):
			continue
		if entry["bonus_applied"]:
			return false
		entry["bonus_applied"] = true
		section["xp"] += int(entry["base_xp"]) * (multiplier - 1)
		if not _write(section):
			return false
		var held: Variant = _live.get(String(award_id))
		if held is WeakRef:
			var award: XpAward = (held as WeakRef).get_ref() as XpAward
			if award != null:
				award.bonus_applied = true
		xp_changed.emit()
		return true
	return false


## The section with every field present and valid; a malformed award entry is skipped with a
## warning.
func _read() -> Dictionary:
	var raw: Dictionary = _save.get_section(SECTION)
	var section: Dictionary = {
		"xp": maxi(0, int(raw.get("xp", 0))),
		"next_award_id": maxi(1, int(raw.get("next_award_id", 1))),
		"awards": [],
		"lessons": [],
	}
	for entry: Variant in raw.get("awards", []) as Array:
		if _entry_ok(entry):
			(section["awards"] as Array).append(entry)
		else:
			_report_warning("Progression: skipped a malformed award entry")
	for lesson: Variant in raw.get("lessons", []) as Array:
		(section["lessons"] as Array).append(str(lesson))
	return section


## The XP of a finished skirmish, or -1 for an unknown outcome or level.
func _skirmish_xp(summary: MatchSummary) -> int:
	var outcome: StringName = summary.outcome
	if outcome == MatchSummary.OUTCOME_SURRENDER:
		outcome = MatchSummary.OUTCOME_LOSS
	if not _def.outcome_xp.has(outcome):
		return -1
	if not _def.level_percent.has(summary.level):
		_report_error("Progression: unknown level '%s', no award" % summary.level)
		return -1
	var ticks_per_minute: int = Sim.TICK_RATE * SECONDS_PER_MINUTE
	@warning_ignore("integer_division")
	var minutes: int = maxi(0, summary.ticks) / ticks_per_minute
	var bonus: int = mini(minutes * _def.xp_per_minute, _def.minute_cap)
	@warning_ignore("integer_division")
	return _def.outcome_xp[outcome] * _def.level_percent[summary.level] / PERCENT + bonus


## Gives `award` the next id and keeps it among the last `awards_kept` (open to `apply_bonus`).
func _open_award(section: Dictionary, award: XpAward) -> void:
	award.id = StringName("a%d" % section["next_award_id"])
	section["next_award_id"] += 1
	var awards: Array = section["awards"]
	awards.append({"id": String(award.id), "base_xp": award.base_xp, "bonus_applied": false})
	while awards.size() > _def.awards_kept:
		awards.pop_front()


func _read_missions() -> MissionProgress:
	return MissionProgress.read(_save.get_section(MissionProgress.SECTION), _report_warning)


## A mission try (ADR 0056 section 13). A loss, a draw or a surrender pays nothing and changes
## nothing (null). A win records the stars and the time in `missions` and pays the first win and
## each new star once; a replay with no new star is an award of 0 XP with the empty id (no Double
## XP). An award that pays gets an id like a skirmish's, so the Double XP offer can apply. Both
## sections are written in this frame; when `progress` is refused, `missions` is put back.
func _award_mission(summary: MatchSummary, section: Dictionary, career: CareerStats) -> XpAward:
	var mission: MissionDef = _missions.find(summary.mission_id) if _missions != null else null
	if mission == null:
		_report_error("Progression: unknown mission '%s', no award" % summary.mission_id)
		return null
	if summary.outcome != MatchSummary.OUTCOME_WIN:
		return null
	var before: Dictionary = _save.get_section(MissionProgress.SECTION)
	var progress: MissionProgress = MissionProgress.read(before, _report_warning)
	var award: XpAward = XpAward.new()
	award.stars = mission.stars_for(summary)
	award.new_stars = maxi(0, award.stars - progress.stars_of(mission.id))
	award.base_xp = progress.record_win(
		mission.id, award.stars, summary.ticks, _def.mission_xp, _def.star_xp
	)
	if award.base_xp > 0:
		_open_award(section, award)
	section["xp"] += award.base_xp
	if not _save.set_section(MissionProgress.SECTION, progress.to_section()):
		_report_error("Progression: the save refused section 'missions'; no change made")
		return null
	if not _write(section):
		_save.set_section(MissionProgress.SECTION, before)
		return null
	# `career` is written too (unchanged counters): it freezes the back-fill before an award id
	# that was no skirmish could count as one.
	_record_trophies(career, award, summary, progress)
	if award.id != &"":
		_live[String(award.id)] = weakref(award)
	if award.base_xp > 0:
		xp_changed.emit()
	return award


func _read_career(next_award_id: int) -> CareerStats:
	return CareerStats.read(_save.get_section(CareerStats.SECTION), next_award_id, _report_warning)


func _lessons_done() -> PackedStringArray:
	var done: PackedStringArray = PackedStringArray()
	var saved: Variant = _save.get_section(TUTORIAL_SECTION).get("done", [])
	for lesson: Variant in saved if saved is Array or saved is PackedStringArray else []:
		done.append(str(lesson))
	return done


## After the XP is written: checks the trophies, saves `career` when a skirmish was recorded or a
## trophy is new, and puts the new ids on `award`. A refused `career` write costs the trophies,
## never the XP.
func _record_trophies(
	career: CareerStats, award: XpAward, summary: MatchSummary, progress: MissionProgress = null
) -> void:
	var found: Array[StringName] = []
	if _catalog != null:
		found = TrophyRules.newly_earned(
			_catalog,
			career,
			_lessons_done(),
			summary,
			progress if progress != null else _read_missions(),
			_missions
		)
	var changed: bool = (
		summary.lesson_id == &"" and summary.outcome != MatchSummary.OUTCOME_ABANDONED
	)
	if found.is_empty():
		if changed and not _save.set_section(CareerStats.SECTION, career.to_section()):
			_report_error("Progression: the save refused section 'career'; no trophies")
		return
	if _stamp(career, found):
		award.trophies = found


func _stamp(career: CareerStats, found: Array[StringName]) -> bool:
	for id: StringName in found:
		career.earned.append(String(id))
	if _save.set_section(CareerStats.SECTION, career.to_section()):
		return true
	_report_error("Progression: the save refused section 'career'; no trophies")
	return false


func _entry_ok(entry: Variant) -> bool:
	if not entry is Dictionary:
		return false
	var row: Dictionary = entry
	return (
		row.get("id") is String and row.get("base_xp") is int and row.get("bonus_applied") is bool
	)


func _writable() -> bool:
	if _save.is_read_only():
		_report_warning("Progression: the save is read-only (newer version); no change made")
		return false
	return true


func _write(section: Dictionary) -> bool:
	if _save.set_section(SECTION, section):
		return true
	_report_error("Progression: the save refused section 'progress'; no change made")
	return false


func _award_from(entry: Dictionary) -> XpAward:
	var award: XpAward = XpAward.new()
	award.id = StringName(entry["id"])
	award.base_xp = entry["base_xp"]
	award.bonus_applied = entry["bonus_applied"]
	return award


func _def_problem(def: ProgressionDef) -> String:
	if def == null:
		return "not loadable"
	var problem: String = _ranks_problem(def)
	if (
		problem == ""
		and mini(mini(def.xp_per_minute, def.minute_cap), mini(def.lesson_xp, def.mission_xp)) < 0
	):
		problem = "XP values must not be negative"
	if problem == "" and def.star_xp < 0:
		problem = "XP values must not be negative"
	if problem == "" and (def.awards_kept < 1 or def.min_bonus_multiplier < 2):
		problem = "awards_kept must be at least 1 and min_bonus_multiplier at least 2"
	for row: Dictionary in def.unlocks:
		if problem == "" and not (row.has(&"kind") and row.has(&"id") and row.get(&"rank") is int):
			problem = "an unlock row needs kind, id and rank"
	return problem


func _ranks_problem(def: ProgressionDef) -> String:
	if def.rank_xp.is_empty() or def.rank_xp[0] != 0:
		return "rank_xp must start at 0"
	if def.rank_titles.size() != def.rank_xp.size():
		return "rank_titles must match rank_xp in length"
	for index: int in range(1, def.rank_xp.size()):
		if def.rank_xp[index] <= def.rank_xp[index - 1]:
			return "rank_xp must rise"
	return ""


func _report_error(text: String) -> void:
	if error_sink.is_valid():
		error_sink.call(text)
	else:
		push_error(text)


func _report_warning(text: String) -> void:
	if error_sink.is_valid():
		error_sink.call(text)
	else:
		push_warning(text)
