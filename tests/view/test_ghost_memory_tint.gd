extends GdUnitTestSuite
## The ghosts' dim under a wired fog (P215 follow-up): `GhostMemoryLayer.dim_colour` is the dim of
## a wall under the same fog (`IsoAtlas.state_colour` toward `FogLayer.fog_rgb`), so a remembered
## building lies under the veil's tint. The unwired dim is `test_ghost_memory_layer.gd`'s.


func test_under_a_fog_the_dim_is_a_dimmed_walls_toward_the_fogs_colour() -> void:
	# A wired fog sets the dim: the same colour `WallLayer` gives a dimmed wall under it (P215).
	var fog: FogLayer = auto_free(FogLayer.new())
	fog.explored_alpha = 140
	fog.fog_rgb = Color("1B2430")
	var ghosts: GhostMemoryLayer = auto_free(GhostMemoryLayer.new())
	ghosts.fog = fog
	var dim: Color = ghosts.dim_colour()
	assert_that(dim).is_equal(IsoAtlas.state_colour(true, 140, Color("1B2430")))
	assert_float(dim.b).is_greater(dim.r)  # Toward the veil's blue-grey, not neutral grey.
	assert_float(dim.a).is_equal(1.0)
	# The fog's own alpha wins over the layer's copy.
	ghosts.explored_alpha = 0
	fog.explored_alpha = 255
	assert_that(ghosts.dim_colour()).is_equal(IsoAtlas.state_colour(true, 255, fog.fog_rgb))
	# A black fog is exactly the old dim.
	fog.explored_alpha = 140
	fog.fog_rgb = Color.BLACK
	var keep: float = (255.0 - 140.0) / 255.0
	assert_that(ghosts.dim_colour()).is_equal(Color(keep, keep, keep, 1.0))
