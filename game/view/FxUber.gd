class_name FxUber
extends Node2D
## The FX uber material of one host layer (ADR 0059 section 2, plan row P770): a child canvas item
## carrying `fx_uber.gdshader`, one per host (`AirFx`, `EffectsLayer`), so the effects cost one more
## draw call each (PerfBases 20 / 21 / 27). It draws nothing yet: every effect of the hosts still
## draws as before, in the host's own item with no material, which is the passthrough. P771 and
## P773 put the flames and fireballs here, in the coded modes of the shader (`FxShade.Mode`).
## The item is made once in `attach`; a frame only sets one uniform. `reduced` (LifeSettings) drops
## the material, so a quad that finds its way here draws as the plain item does. View code only.

const SHADER_PATH: String = "res://game/view/fx_uber.gdshader"

static var _shader: Shader = null

## Called as `painter.call(self)` in `_draw`: it paints the coded quads into this item.
var painter: Callable = Callable()

var _made: ShaderMaterial = null
var _look: LifeSettings = null


## The shader, loaded once.
static func shader() -> Shader:
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	return _shader


## A new uber material (coded mode on, FxNoise's texture bound, match time 0).
static func make_material(look: LifeSettings = null) -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = shader()
	made.set_shader_parameter(&"use_code", true)
	made.set_shader_parameter(&"now_ms", 0.0)
	made.set_shader_parameter(&"noise", FxNoise.texture())
	set_look(made, look if look != null else LifeSettings.new())
	return made


## Sets the ramp, the flicker, the cooling and the glow colour of `made` from `look`.
static func set_look(made: ShaderMaterial, look: LifeSettings) -> void:
	for stop: int in mini(look.flame_ramp.size(), 5):
		var color: Color = look.flame_ramp[stop]
		made.set_shader_parameter(StringName("ramp%d" % stop), Vector3(color.r, color.g, color.b))
	made.set_shader_parameter(
		&"glow_color", Vector3(look.glow_color.r, look.glow_color.g, look.glow_color.b)
	)
	for end: int in mini(look.glow_tints.size(), 3):
		var tint: Color = look.glow_tints[end]
		made.set_shader_parameter(StringName("glow_tint%d" % end), Vector3(tint.r, tint.g, tint.b))
	made.set_shader_parameter(&"flicker", look.flame_flicker)
	made.set_shader_parameter(&"cool", look.flame_cool)
	made.set_shader_parameter(&"fireball_cool", look.fireball_cool)


## Adds the item to `host` and returns it.
static func attach(host: Node2D) -> FxUber:
	var item: FxUber = FxUber.new()
	item.name = &"FxUber"
	item._made = make_material()
	item.material = item._made
	item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # The UV cell is read through it.
	host.add_child(item)
	return item


## Match time for the shader, in ms (`LifeClock`), and the host's reduced switch.
func follow(now_ms: float, reduced: bool, look: LifeSettings = null) -> void:
	if look != null and look != _look:
		_look = look
		set_look(_made, look)
	if reduced:
		if material != null:
			material = null
		return
	if material == null:
		material = _made
	_made.set_shader_parameter(&"now_ms", now_ms)


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
