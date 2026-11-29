shader_type canvas_item;
// The team recolour on the GPU (ADR 0053 section 4, plan row P644a). TeamRecolour.gd is its twin and
// reference: change one and the other in the same PR. One pass per player at match start, never per
// frame. The strip holds sRGB-encoded 8-bit values, and Compatibility's 2D has no linear path, so the
// exact piecewise sRGB curve is done here, in highp. GLSL ES 3.0 / WebGL 2 subset: texture() with
// nearest filtering, no screen texture, no derivatives, no loops, no integer textures.
// blend_disabled writes the straight (not premultiplied) colour and alpha into the target as they are.
render_mode unshaded, blend_disabled;

uniform sampler2D strip : filter_nearest, repeat_disable;
// The sentinel's mid and the player's mid as linear albedo; TeamRecolourPass sets both.
uniform highp vec3 source_albedo = vec3(0.644, 0.0343, 0.644);
uniform highp vec3 target_albedo = vec3(0.807, 0.138, 0.0137);

highp vec3 srgb_to_linear(highp vec3 c) {
	highp vec3 low = c / 12.92;
	highp vec3 high = pow((c + vec3(0.055)) / 1.055, vec3(2.4));
	return mix(high, low, step(c, vec3(0.04045)));
}

highp vec3 linear_to_srgb(highp vec3 c) {
	highp vec3 v = clamp(c, vec3(0.0), vec3(1.0));
	highp vec3 low = v * 12.92;
	highp vec3 high = 1.055 * pow(v, vec3(1.0 / 2.4)) - vec3(0.055);
	return mix(high, low, step(v, vec3(0.0031308)));
}

void fragment() {
	vec4 s = texture(strip, UV);
	highp vec3 c = srgb_to_linear(s.rgb);
	highp float m = min(c.r, c.b);
	highp float k = (source_albedo.r - source_albedo.g) / source_albedo.r;
	highp float w = 0.0;
	if (m > 0.0001) {
		w = clamp((m - c.g) / m / k, 0.0, 1.0);
	}
	if (w > 0.0) {
		highp float er = w * c.r / source_albedo.r;
		highp float eb = w * c.b / source_albedo.b;
		highp vec3 e = vec3(er, 0.5 * (er + eb), eb);
		highp vec3 o = max(c + e * (target_albedo - source_albedo), vec3(0.0));
		COLOR = vec4(linear_to_srgb(o), s.a);
	} else {
		COLOR = s;
	}
}
