shader_type canvas_item;
// The FX uber material (ADR 0059 section 2, plan row P770). FxShade.gd is its twin and reference:
// change one and the other in the same PR. One material per host layer (AirFx, EffectsLayer), on one
// child canvas item, so the effects cost one more draw call per host. Premultiplied alpha lets a
// quad choose its blend by the alpha it writes: a = 0 adds (flames, glow), a > 0 mixes (smoke).
// GLSL ES 3.00 / WebGL 2 subset: texture() with fixed offsets, no TIME (match time comes in as
// `now_ms`, LifeClock's), no screen texture, no derivatives, no loops.
//
// use_code = false is the passthrough: COLOR (the texture times the modulate, as the engine makes
// it) is only premultiplied, so a host's draw looks as it does with no material. It is what `reduced`
// and the render test compare against the plain draw.
// use_code = true reads the quad from its vertex colour (8 bits a channel): r = mode * 32,
// g = age (0 to 255 for 0 to 1), b = seed (0 to 255), a = alpha. Mode 0 draws nothing.
render_mode blend_premul_alpha;

uniform bool use_code = true;
uniform highp float now_ms = 0.0;
// FxNoise.gd's 128 x 128 white noise (L8), made from LifeClock.mix; linear and repeating.
uniform sampler2D noise : filter_linear, repeat_enable;

// The raw vertex colour: in fragment(), COLOR is already multiplied by the texture.
varying flat vec4 code;

const float NOISE_SIDE = 128.0;

void vertex() {
	code = COLOR;
}

void fragment() {
	if (!use_code) {
		COLOR.rgb *= COLOR.a;
	} else {
		ivec4 b = ivec4(floor(code * 255.0 + 0.5));
		int mode = (b.x + 16) / 32;
		float age = float(b.y) / 255.0;
		float seed = float(b.z);
		float alpha = float(b.w) / 255.0;
		vec4 tex = texture(TEXTURE, UV);
		if (mode == 1) { // a sprite, mixed
			COLOR = vec4(tex.rgb * tex.a * alpha, tex.a * alpha);
		} else if (mode == 2) { // a sprite, added
			COLOR = vec4(tex.rgb * tex.a * alpha, 0.0);
		} else if (mode == 3) { // the noise probe, added: one noise texel per pixel (nearest)
			highp vec2 p = UV * 4.0 + vec2(seed / 256.0 + 0.0009765625 + age, -now_ms * 0.001);
			vec2 texel = floor(p * NOISE_SIDE);
			float v = texture(noise, (texel + 0.5) / NOISE_SIDE).r;
			COLOR = vec4(vec3(v * alpha), 0.0);
		} else {
			COLOR = vec4(0.0);
		}
	}
}
