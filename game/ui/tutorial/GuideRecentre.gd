class_name GuideRecentre
extends RefCounted
## Where the camera should look when a beat starts (plan row TUT1): the world point of the beat's
## subject when that subject is off the screen, else nothing. Pure: it reads the step, the camera,
## the unit anchor and the safe rect. A beat that asks the player to pan stands as it is.


## The world point (px) to centre on, or `Vector2.INF` for none: the step's tile or unit, only when
## it lies outside `safe` (a tile under the HUD counts as on screen; the hand's drag covers that).
static func target(
	beat: TutorialBeatDef,
	aim: TutorialLeadInDef,
	camera: RtsCamera,
	unit: GuideUnitAnchor,
	safe: Rect2
) -> Vector2:
	if beat == null or aim == null or camera == null:
		return Vector2.INF
	if beat.kind == TutorialConditions.Kind.CAMERA_PANNED:
		return Vector2.INF
	match aim.anchor:
		TutorialBeatDef.Anchor.TILE:
			var world: Vector2 = IsoProjection.cell_centre_px(aim.anchor_tile.x, aim.anchor_tile.y)
			return Vector2.INF if safe.has_point(camera.world_to_screen(world)) else world
		TutorialBeatDef.Anchor.UNIT:
			if unit == null or unit.point == Vector2.INF or safe.has_point(unit.point):
				return Vector2.INF
			return camera.screen_to_world(unit.point)
	return Vector2.INF
