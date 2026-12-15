extends WorldSort
## A WorldSort that has no sheet for the Kite Crew (`renew_drone`): a flyer whose type has no art
## (`test_air_layer`'s marker case; every shipped flyer has art since P266).

const DRONE: StringName = &"renew_drone"


func sheet(art_id: StringName) -> IsoSheetDef:
	return null if art_id == DRONE else super(art_id)
