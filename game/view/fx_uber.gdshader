shader_type canvas_item;
// The FX uber material (ADR 0059 section 2, plan row P770). FxShade.gd is its twin and reference:
// change one and the other in the same PR. One material per host layer (AirFx, EffectsLayer), on one
// child canvas item, so the effects cost one more draw call per host. Premultiplied alpha lets a
// quad choose its blend by the alpha it writes: a = 0 adds (flames, glow), a > 0 mixes (smoke).
// GLSL ES 3.00 / WebGL 2 subset: texture() with fixed offsets, no TIME (match time comes in as
// `now_ms`, LifeClock's), no screen texture, no derivatives, no loops (the four octaves are unrolled).
//
// use_code = false is the passthrough: COLOR (the texture times the modulate, as the engine makes
// it) is only premultiplied, so a host's draw looks as it does with no material. It is what `reduced`
// and the render test compare against the plain draw.
// use_code = true reads the quad from its vertex colour (8 bits a channel): r = mode * 32 (mode 8,
// the fireball, is r = 255: the byte's top), g = age (0 to 255 for 0 to 1), b = seed (0 to 255),
// a = alpha. Mode 0 draws nothing.
// The procedural modes (3 probe, 4 flame, 5 glow, 6 jet, 7 tinted glow, 8 fireball; P771, P281,
// P773) take their local UV (0..1 over the quad) from the red and green of the texture: the quad
// draws FxPage's UV cell (UV itself is page space).
// A flame has its base at v = 1; a jet is the same flame lying down, its base at u = 0.
render_mode blend_premul_alpha;

uniform bool use_code = true;
uniform highp float now_ms = 0.0;
// FxNoise.gd's 128 x 128 white noise (L8), made from LifeClock.mix; linear and repeating.
uniform sampler2D noise : filter_linear, repeat_enable;
// The look (LifeSettings, set by FxUber): the blackbody ramp's five stops from cold to hot, the
// glow's colour, the flicker's share of the width and how fast age cools the flame.
uniform vec3 ramp0 = vec3(0.35, 0.02, 0.0);
uniform vec3 ramp1 = vec3(0.85, 0.12, 0.02);
uniform vec3 ramp2 = vec3(1.0, 0.42, 0.05);
uniform vec3 ramp3 = vec3(1.0, 0.88, 0.32);
uniform vec3 ramp4 = vec3(1.0, 0.97, 0.78);
uniform vec3 glow_color = vec3(0.8, 0.32, 0.06);
// The three stops of a tinted glow (mode 7): the seed byte blends from the first through the second.
uniform vec3 glow_tint0 = vec3(1.0, 0.72, 0.3);
uniform vec3 glow_tint1 = vec3(0.35, 0.95, 0.72);
uniform vec3 glow_tint2 = vec3(0.85, 0.93, 1.0);
uniform float flicker = 0.35;
uniform float cool = 0.25;
// How far a whole age cools the fireball (P773): white-hot at birth, red near its end.
uniform float fireball_cool = 0.9;

// The raw vertex colour: in fragment(), COLOR is already multiplied by the texture.
varying flat vec4 code;

const float NOISE_SIDE = 128.0;

// Octave scales in noise tiles per quad (3, 6, 12 and 24 texels): value noise from the texture.
const vec4 OCTAVES = vec4(0.0234375, 0.046875, 0.09375, 0.1875);

// Value noise at `p` (noise tiles): the four texels round it by exact fetches, mixed in float, which
// is what a linear, repeating sampler would give but the same bytes on every GPU (the filter's own
// 8-bit weights differ from one GPU to the next and the flame's edges are steep).
float texel_at(ivec2 c) {
	return texelFetch(noise, c & ivec2(127), 0).r;
}

float value(highp vec2 p) {
	highp vec2 q = p * NOISE_SIDE - 0.5;
	highp vec2 base = floor(q);
	vec2 w = q - base;
	ivec2 c = ivec2(base);
	float top = mix(texel_at(c), texel_at(c + ivec2(1, 0)), w.x);
	float low = mix(texel_at(c + ivec2(0, 1)), texel_at(c + ivec2(1, 1)), w.x);
	return mix(top, low, w.y);
}

// `value` with a smoothstep fade between the texels (P773): the same four fetches, but no crease
// at the texel lines, so a large fireball shows no square steps.
float smooth_value(highp vec2 p) {
	highp vec2 q = p * NOISE_SIDE - 0.5;
	highp vec2 base = floor(q);
	vec2 t = q - base;
	vec2 w = t * t * (3.0 - 2.0 * t);
	ivec2 c = ivec2(base);
	float top = mix(texel_at(c), texel_at(c + ivec2(1, 0)), w.x);
	float low = mix(texel_at(c + ivec2(0, 1)), texel_at(c + ivec2(1, 1)), w.x);
	return mix(top, low, w.y);
}

// The flow repeats every 320 s (every octave and the flicker go a whole number of noise tiles in it),
// so a long match keeps the float's precision: `ms` is the match time modulo FLOW_MS.
const float FLOW_MS = 320000.0;

// One octave of flame noise at the local UV, flowing up 1.2 quads a second.
float octave(highp vec2 luv, highp float ms, float scale, vec2 shift) {
	highp float flow = fract(ms * (0.0012 * scale));
	return value(luv * scale + vec2(0.0, flow) + shift);
}

// `octave` on the smooth noise, its grid turned by the rotation (c, s) round the quad's middle:
// the fireball's two octaves turn apart, so their texel grids never line up into squares.
float smooth_octave(highp vec2 luv, highp float ms, float scale, vec2 shift, vec2 cs) {
	highp vec2 d = luv - 0.5;
	highp vec2 turned = vec2(cs.x * d.x - cs.y * d.y, cs.y * d.x + cs.x * d.y) + 0.5;
	highp float flow = fract(ms * (0.0012 * scale));
	return smooth_value(turned * scale + vec2(0.0, flow) + shift);
}

vec3 ramp(float heat) {
	float s = heat * 4.0;
	vec3 c = mix(ramp0, ramp1, clamp(s, 0.0, 1.0));
	c = mix(c, ramp2, clamp(s - 1.0, 0.0, 1.0));
	c = mix(c, ramp3, clamp(s - 2.0, 0.0, 1.0));
	return mix(c, ramp4, clamp(s - 3.0, 0.0, 1.0));
}

// The flame: a tapering body that sways and is bitten by the noise, hot in its core.
vec3 flame(highp vec2 luv, float age, float seed, highp float ms) {
	float h = 1.0 - luv.y;
	float x = luv.x * 2.0 - 1.0;
	vec2 o = vec2(seed / 256.0, seed / 100.0);
	float n1 = octave(luv, ms, OCTAVES.x, o);
	float n2 = octave(luv, ms, OCTAVES.y, o + vec2(0.37, 0.61));
	float n3 = octave(luv, ms, OCTAVES.z, o + vec2(0.74, 0.22));
	float n4 = octave(luv, ms, OCTAVES.w, o + vec2(0.11, 0.83));
	float flick = value(vec2(seed / 256.0, fract(ms * 0.0000625))) - 0.5;
	float sway = (n1 * 0.6 + n2 * 0.4 - 0.5) * 1.6 * h;
	float r = mix(0.85, 0.15, h) * (1.0 + flicker * flick * 2.0);
	float body = 1.0 - abs(x - sway) / r;
	float bite = (n3 * 0.6 + n4 * 0.4 - 0.5) * (0.4 + h);
	float inten = clamp((body + bite - h * 0.35) * 5.6, 0.0, 1.0) * clamp((1.0 - h) * 3.0, 0.0, 1.0);
	float heat = clamp(inten * (1.4 - 0.4 * h) - age * cool, 0.0, 1.0);
	return ramp(heat) * (min(inten * 1.5, 1.0) * clamp(h * 10.0 - 0.8 + (n4 - 0.5) * 2.0, 0.0, 1.0));
}

// The fireball (P773): a round ball whose edge billows with two octaves of the rising smooth
// noise, hot in its core; age cools it through the ramp from white to red. The quad's size swells it (FlashPlan).
vec3 fireball(highp vec2 luv, float age, float seed, highp float ms) {
	vec2 d = (luv - 0.5) * 2.0;
	float r = length(d);
	vec2 o = vec2(seed / 256.0, seed / 100.0);
	float n2 = smooth_octave(luv, ms, OCTAVES.y, o + vec2(0.37, 0.61), vec2(0.8, 0.6));
	float n3 = smooth_octave(luv, ms, OCTAVES.z, o + vec2(0.74, 0.22), vec2(0.96, -0.28));
	float edge = 1.0 - r + (n2 * 0.6 + n3 * 0.4 - 0.5) * 0.6;
	// The billow stays inside the quad: nothing reaches its sides (r = 1 at their midpoints).
	float inten = clamp(edge * 2.0, 0.0, 1.0) * clamp((1.0 - r) * 8.0, 0.0, 1.0);
	float core = clamp(1.0 - r * 1.2 + (n3 - 0.5) * 0.4, 0.0, 1.0);
	float heat = clamp(core * 1.2 + 0.15 - age * fireball_cool, 0.0, 1.0);
	return ramp(heat) * inten;
}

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
			highp vec2 p = tex.rg * 0.25 + vec2(seed / 256.0 + 0.0009765625 + age, -now_ms * 0.001);
			vec2 texel = floor(p * NOISE_SIDE);
			float v = texture(noise, (texel + 0.5) / NOISE_SIDE).r;
			COLOR = vec4(vec3(v * alpha), 0.0);
		} else if (mode == 4) { // a flame, added
			COLOR = vec4(flame(tex.rg, age, seed, mod(now_ms, FLOW_MS)) * alpha, 0.0);
		} else if (mode == 5) { // a glow, added: a radial ramp
			float g = clamp(1.0 - length((tex.rg - 0.5) * 2.0), 0.0, 1.0);
			COLOR = vec4(glow_color * (g * g * alpha), 0.0);
		} else if (mode == 7) { // a tinted glow, added: the radial ramp in a colour from the seed byte
			float g = clamp(1.0 - length((tex.rg - 0.5) * 2.0), 0.0, 1.0);
			float s = seed / 255.0 * 2.0;
			vec3 tint = mix(mix(glow_tint0, glow_tint1, clamp(s, 0.0, 1.0)), glow_tint2, clamp(s - 1.0, 0.0, 1.0));
			COLOR = vec4(tint * (g * g * alpha), 0.0);
		} else if (mode == 8) { // a fireball, added
			COLOR = vec4(fireball(tex.rg, age, seed, mod(now_ms, FLOW_MS)) * alpha, 0.0);
		} else if (mode == 6) { // a jet, added: a flame lying down, its base at u = 0
			COLOR = vec4(flame(vec2(tex.g, 1.0 - tex.r), age, seed, mod(now_ms, FLOW_MS)) * alpha, 0.0);
		} else {
			COLOR = vec4(0.0);
		}
	}
}
