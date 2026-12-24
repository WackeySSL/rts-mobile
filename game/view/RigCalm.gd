class_name RigCalm
extends RefCounted
## Which rigs `UnitLayer` may leave alone for a frame (row 274, part 8). A rig is calm once a whole
## pass found nothing left to do for it: its unit stands with no target, off a dock and not setting
## up, hull and turret are where they should be, no wall is near, and what its idle record shows
## holds until `UnitRig.calm_to` (idle-clock ms). The layer then asks each frame only whether that
## still stands; when it does not, or the time is up, the rig takes the full pass again.
## What all rigs share (the relief, the walls, the fog, the settings) is asked once a pass, `begin`.

var rows: int = 0  ## Rigs left alone so far (a test hook).
var panned: bool = false  ## The view moved since the last pass: a calm rig may have come into it.
var _now_ms: float = -1.0
var _view: Rect2 = Rect2()
var _field: ReliefField = null
var _cover: int = -1
var _fogged: bool = false
var _player: int = -1
var _life: LifeSettings = null
var _reduced: bool = false


## Whether the last whole pass placed every rig for match time `now_ms` on relief `field`: then a
## rig on low ground stands at its unit's ground point as drawn now (the health bars, row 283).
func placed(now_ms: float, field: ReliefField) -> bool:
	return now_ms == _now_ms and field == _field


## Starts a whole pass at match time `now_ms`; false when something all rigs share changed, so
## that none is calm in it.
func begin(
	view: Rect2,
	field: ReliefField,
	cover: int,
	fogged: bool,
	player: int,
	life: LifeSettings,
	now_ms: float
) -> bool:
	_now_ms = now_ms
	panned = view != _view
	var same: bool = field == _field and cover == _cover and fogged == _fogged
	same = same and player == _player and life == _life and life.reduced == _reduced
	_view = view
	_field = field
	_cover = cover
	_fogged = fogged
	_player = player
	_life = life
	_reduced = life.reduced
	return same


## `rig` rests with nothing left to do in this pass: calm from now on, unless a wall is near.
## `shown` is whether its cell `cell` lets it be seen.
func settle(rig: UnitRig, shown: bool, cell: int) -> void:
	var sil: RigSilhouette = rig.silhouette
	if sil != null and (sil.near or sil.on or sil.cover != _cover):
		return
	rig.calm_walks = rig.pose.quarter > 0
	var idle: RigLife.Idle = rig.idle
	rig.calm_in_view = _view.has_point(rig.rest_at)
	rig.calm_shown = shown
	rig.calm_cell = cell
	rig.calm_to = INF
	if rig.calm_walks:
		rig.calm_to = idle.pose_to
	elif idle.live and idle.turns and shown and rig.calm_in_view:
		rig.calm_to = idle.look_to
