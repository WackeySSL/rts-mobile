class_name ArtPalette
extends RefCounted
## The colours of the art generator (ADR 0023 sections 5 and 6, assets/art/STYLE.md "Light" and
## "Palette per faction"). A material is one hex colour, the colour of its left face (the mid tone);
## the top and the right face are the same colour at 100 % and 62 % of the top (Spec 02: top 100 %,
## left 82 %, right 62 %). The material `team` is the sentinel key triad, light, mid and dark.

const TEAM: StringName = &"team"
## The three levels of a face: lit from above, the left face, the right face.
const TOP: int = 0
const LEFT: int = 1
const RIGHT: int = 2
const SHADES: Array[float] = [1.0, 0.82, 0.62]
## The one sentinel key triad (light, mid, dark; ADR 0050 section 3): magenta at hue 300, a colour
## the game never shows, because the match-start bake replaces these three hex strings with the
## player's triad and nothing else. Only the team marker is painted in it; each faction's own
## colour is a fixed material (`FACTION`), which the bake never changes.
const SENTINEL: Array[String] = ["#F07AF0", "#D234D2", "#9A1F9A"]
## The key triad of each faction: the sentinel for both (the per-faction triads are retired).
const KEYS: Dictionary[StringName, Array] = {&"fossil": SENTINEL, &"renew": SENTINEL}
## The fixed faction material: Ironward orange, Facet blue (the HUD accents' hues, STYLE.md).
const FACTION: StringName = &"faction"
## The gunmetal family (P658): the neutral dark bodies of the detail-2 units under the team panels,
## `gunmetal` the dark running gear and trim, `gunbody` the hull slab, `gunsteel` the metal that
## shows (guns, rims, wheel hubs). They sit apart from `iron`, `steel` and `olive`, which the
## buildings and the older models still use. Facet has the first and the last (graphite and
## titanium darkened).
## `captive` (P728, Michael 2026-11-29): flare green, the coveralls of the mission captives, who
## never carry a team colour; far from all eight player triads, near the extraction smoke on
## purpose.
## ADR 0023 section 6 as changed by the key band: rust #6E5D50, lamp #FFF1D6 (warm white), glass
## #B4C8CF and mint #A8F5B0 replace the canvas colours that fell in a key colour's hue band.
## Facet's `brine` (ADR 0061 section 7, P819) is the milky, mint-white lithium brine seen through
## the tanker's glass tank: lighter and more saturated than `glass`, so the cargo reads as a liquid.
const MATERIALS: Dictionary[StringName, Dictionary] = {
	&"fossil":
	{
		&"steel": "#6B7366",
		&"concrete": "#9F9A8E",
		&"rust": "#6E5D50",
		&"iron": "#3B3F39",
		&"lamp": "#FFF1D6",
		&"olive": "#7D8562",
		&"gunmetal": "#2B2E32",
		&"gunsteel": "#5C6066",
		&"gunbody": "#4A4D52",
		&"faction": "#FF6E1F",
		&"captive": "#39BF5D",
	},
	&"renew":
	{
		&"ceramic": "#D5DBDC",
		&"graphite": "#414A51",
		&"titanium": "#8A9398",
		&"glass": "#B4C8CF",
		&"bluegrey": "#7D8B96",
		&"gunmetal": "#2B2E32",
		&"gunsteel": "#5C6066",
		&"mint": "#A8F5B0",
		&"brine": "#BFF2DA",
		&"faction": "#40A3FF",
		&"captive": "#39BF5D",
	},
}
## The materials of the damage stages (ADR 0029 section 5), the same in both factions and outside
## both key bands: `slab` a concrete slab's edge, `hole` a blown pane (near-black blue-grey),
## `rebar` rust-dark, `beam` steel. `interior`, the dark room, has two flat tones instead
## (`INTERIOR_TONES`).
const SHARED: Dictionary[StringName, String] = {
	&"slab": "#8F8A7F", &"hole": "#20262B", &"rebar": "#4A4038", &"beam": "#5C645B"
}
const INTERIOR: StringName = &"interior"
## The two flat tones of `interior`: the top and left faces, and the right faces (no light ramp).
const INTERIOR_TONES: Array[String] = ["#1A1715", "#100E0D"]
const BAND_DEGREES: float = 20.0  ## ADR 0023 section 5: the key band's half width.
const BAND_SATURATION: float = 0.30  ## ... and the least saturation of a colour in it.
## The colour a `char` move mixes a group towards (ADR 0028 section 3): soot-black with a warm
## cast, outside both factions' key bands.
const CHAR: String = "#2A2522"
const DARK_EDGE: float = 0.45  ## The edge of a material: its mid tone at this factor.
## A projectile's baked light (plan row P881): a face's shade (`ArtRender.LIGHT_BASE` plus its
## normal on `ArtRender.LIGHT`, about 0.42 to 1.02) runs through `LIT_SHADE` and gives a tone of the
## material's mid tone at a factor in `LIT_FACTOR`, with no three-tone cut, so a round body reads
## round. The side away from the light leans towards `LIT_COOL` (up to `LIT_COOL_MIX`), the faces
## nearest the light towards white from `LIT_HIGH_FROM` on (up to `LIT_HIGH_MIX`). Its edge is the
## face's own tone at `LIT_EDGE`, not a dark outline.
const LIT_SHADE: Vector2 = Vector2(0.45, 1.0)
const LIT_FACTOR: Vector2 = Vector2(0.55, 1.22)
const LIT_COOL: String = "#2E3A4A"
const LIT_COOL_MIX: float = 0.38
const LIT_HIGH_FROM: float = 0.8
const LIT_HIGH_MIX: float = 0.3
const LIT_EDGE: float = 0.72
const LIGHT_EDGE: float = 0.4  ## The thin light edge on top faces: top tone towards white.


static func has_material(faction: StringName, material: StringName) -> bool:
	return (
		material == TEAM
		or material == INTERIOR
		or SHARED.has(material)
		or MATERIALS.get(faction, {}).has(material)
	)


## The fill of a face of `material` at `level` (TOP, LEFT or RIGHT), as "#RRGGBB".
static func tone(faction: StringName, material: StringName, level: int) -> String:
	if material == TEAM:
		return KEYS[faction][level]
	if material == INTERIOR:
		return INTERIOR_TONES[1 if level == RIGHT else 0]
	return _hex(_channels(faction, material, SHADES[level] / SHADES[LEFT]))


## The edge of a face: the light edge on a top face, the dark edge on the others.
static func edge(faction: StringName, material: StringName, light: bool) -> String:
	if material == TEAM:
		return KEYS[faction][TOP if light else RIGHT]
	if material == INTERIOR:
		return INTERIOR_TONES[1]
	if not light:
		return _hex(_channels(faction, material, DARK_EDGE))
	var top: Vector3 = _channels(faction, material, SHADES[TOP] / SHADES[LEFT])
	return _hex(top + (Vector3(255.0, 255.0, 255.0) - top) * LIGHT_EDGE)


## The baked light of a projectile's face of `material` at `shade` (see `LIT_SHADE`), "#RRGGBB".
static func lit(faction: StringName, material: StringName, shade: float) -> String:
	var t: float = clampf(inverse_lerp(LIT_SHADE.x, LIT_SHADE.y, shade), 0.0, 1.0)
	var channels: Vector3 = _channels(faction, material, lerpf(LIT_FACTOR.x, LIT_FACTOR.y, t))
	var cool: Color = Color(LIT_COOL)
	channels = channels.lerp(Vector3(cool.r8, cool.g8, cool.b8), LIT_COOL_MIX * (1.0 - t))
	var high: float = clampf(inverse_lerp(LIT_HIGH_FROM, 1.0, t), 0.0, 1.0) * LIT_HIGH_MIX
	channels = channels.lerp(Vector3(255.0, 255.0, 255.0), high)
	return _hex(channels.clamp(Vector3.ZERO, Vector3(255.0, 255.0, 255.0)))


## A lit face's edge: its own fill `hex` at `LIT_EDGE`.
static func lit_edge(hex: String) -> String:
	var fill: Color = Color(hex)
	return _hex(Vector3(fill.r8, fill.g8, fill.b8) * LIT_EDGE)


## `hex` mixed `percent` of the way (0 to 100) towards `CHAR`.
static func scorched(hex: String, percent: float) -> String:
	var from: Color = Color(hex)
	var to: Color = Color(CHAR)
	var k: float = clampf(percent, 0.0, 100.0) / 100.0
	return _hex(Vector3(from.r8, from.g8, from.b8).lerp(Vector3(to.r8, to.g8, to.b8), k))


## Whether `hex` is in the key band of `faction`: a hue within `BAND_DEGREES` of one of its key
## colours and a saturation of at least `BAND_SATURATION`.
static func in_key_band(faction: StringName, hex: String) -> bool:
	var colour: Color = Color(hex)
	if colour.s < BAND_SATURATION:
		return false
	for key: String in KEYS[faction]:
		var gap: float = absf(colour.h * 360.0 - Color(key).h * 360.0)
		if minf(gap, 360.0 - gap) <= BAND_DEGREES:
			return true
	return false


## Whether a `char` of `percent` takes all three key colours of `faction` out of its key band, so
## a charred team face never reads as a wrong team colour (ADR 0029 section 5).
static func char_leaves_band(faction: StringName, percent: float) -> bool:
	for key: String in KEYS[faction]:
		if in_key_band(faction, scorched(key, percent)):
			return false
	return true


static func _channels(faction: StringName, material: StringName, factor: float) -> Vector3:
	var mid: Color = Color(
		SHARED[material] if SHARED.has(material) else MATERIALS[faction][material]
	)
	var scaled: Vector3 = Vector3(mid.r8, mid.g8, mid.b8) * factor
	return scaled.clamp(Vector3.ZERO, Vector3(255.0, 255.0, 255.0))


static func _hex(channels: Vector3) -> String:
	return "#%02X%02X%02X" % [roundi(channels.x), roundi(channels.y), roundi(channels.z)]
