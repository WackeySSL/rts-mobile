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

var _made: ShaderMaterial = null


## The shader, loaded once.
static func shader() -> Shader:
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	return _shader


## A new uber material (coded mode on, FxNoise's texture bound, match time 0).
static func make_material() -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = shader()
	made.set_shader_parameter(&"use_code", true)
	made.set_shader_parameter(&"now_ms", 0.0)
	made.set_shader_parameter(&"noise", FxNoise.texture())
	return made


## Adds the item to `host` and returns it.
static func attach(host: Node2D) -> FxUber:
	var item: FxUber = FxUber.new()
	item.name = &"FxUber"
	item._made = make_material()
	item.material = item._made
	host.add_child(item)
	return item


## Match time for the shader, in ms (`LifeClock`), and the host's reduced switch.
func follow(now_ms: float, reduced: bool) -> void:
	if reduced:
		if material != null:
			material = null
		return
	if material == null:
		material = _made
	_made.set_shader_parameter(&"now_ms", now_ms)
