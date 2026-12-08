class_name RigShadow
extends RefCounted
## The shadow of a unit rig (`UnitLayer`, P687d, ADR 0055). A low rig's is the unsorted `shadow` in
## the hull's direction, drawn at z 2 under the sort. A lifted rig's is drawn inside the y-sort, so
## it takes the sorted copy (`IsoAtlas.SORTED_SHADOW`) in the nearest of its
## `IsoAtlas.SORTED_SHADOW_DIRECTIONS` directions and keeps the sorted batch; where the atlas has no
## copy (a build without a band) it keeps the unsorted one. No state: one call per turn or lift.


## Shows the Shadow of `rig` (a `UnitLayer` rig of `sheet`) facing grid angle `heading` for
## `owner_id`, from the sorted copy while the rig is lifted. The sprite is dressed for its part
## again only when its page changes (low to lifted or back), never on a turn.
static func show(
	sort: WorldSort, rig: UnitRig, sheet: IsoSheetDef, heading: float, owner_id: int
) -> void:
	var sprite: Sprite2D = rig.sprites[UnitLayer.SHADOW] if rig != null else null
	if sprite == null or sheet == null:
		return
	if rig.lift > 0:
		var near: int = UnitLayer.frame_of(heading, IsoAtlas.SORTED_SHADOW_DIRECTIONS)
		var base: int = sort.base_of(sheet, IsoAtlas.SORTED_SHADOW, near, owner_id)
		if base >= 0:
			if sprite.texture != sort.atlas.texture(IsoAtlas.PAGE_SORTED):
				sort.dress(sprite, sheet, IsoAtlas.SORTED_SHADOW)
			sort.show_base(sprite, base, 0)
			return
	if sprite.texture != sort.atlas.texture(IsoAtlas.PAGE_UNSORTED):
		sort.dress(sprite, sheet, IsoAtlas.SHADOW)
	var dir: int = UnitLayer.frame_of(heading, sheet.counts[0])  # The hull is the first part.
	sort.show_frame(sprite, sheet, IsoAtlas.SHADOW, dir, owner_id)
