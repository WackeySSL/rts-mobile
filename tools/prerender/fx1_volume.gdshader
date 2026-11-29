// SPIKE (FX1, not for merge): route B's volumes, baked by bake_fx1.gd. A raymarch through a noise
// density in the unit cube [-1, 1]^3 of the mesh, lit by the bake's sun (`sun_dir`, the rig's
// direction, colour and energy) with a shadow march towards it, plus a sky ambient; fire and the
// blast's core emit by temperature through a blackbody ramp. Our own code; no texture is read.
shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled;

uniform int kind = 0; // 0 smoke, 1 soot, 2 dust, 3 fire, 4 glow, 5 blast
uniform float age = 0.0; // 0..1 of its life; for fire, the loop phase 0..1
uniform float seed = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); // towards the sun, world
uniform vec3 sun_col = vec3(1.0);
uniform vec3 sky_col = vec3(0.4, 0.45, 0.5);

float hash3(vec3 p) {
	uvec3 q = uvec3(ivec3(p));
	uint h = q.x * 1664525u + q.y * 1013904223u + q.z * 2654435761u + 374761393u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return float(h) * (1.0 / 4294967295.0);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = mix(hash3(i), hash3(i + vec3(1, 0, 0)), u.x);
	float b = mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), u.x);
	float c = mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), u.x);
	float d = mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), u.x);
	return mix(mix(a, b, u.y), mix(c, d, u.y), u.z);
}

float fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * noise3(p);
		p = p * 2.07 + vec3(1.3, 7.1, 3.7);
		a *= 0.5;
	}
	return s;
}

vec3 blackbody(float heat) {
	vec3 c = mix(vec3(0.0), vec3(0.6, 0.07, 0.01), smoothstep(0.05, 0.3, heat));
	c = mix(c, vec3(1.0, 0.40, 0.06), smoothstep(0.3, 0.55, heat));
	c = mix(c, vec3(1.0, 0.80, 0.32), smoothstep(0.55, 0.8, heat));
	c = mix(c, vec3(1.0, 0.97, 0.86), smoothstep(0.8, 1.0, heat));
	return c;
}

// Density (x) and temperature (y) at p in the cube.
vec2 field(vec3 p) {
	vec3 s = vec3(seed * 17.0, seed * 5.0, seed * 11.0);
	if (kind == 3) { // fire: a flame tongue up +y, scrolling on a loop (a circle in noise space)
		float ang = age * 6.2831853;
		vec3 flow = vec3(cos(ang), 0.0, sin(ang)) * 0.9;
		float up = p.y * 0.5 + 0.5;
		vec3 q = vec3(p.x * 2.2, p.y * 1.6, p.z * 2.2) + s + flow - vec3(0.0, up * 0.0, 0.0);
		float n = fbm3(q + vec3(0.0, -age * 0.0, 0.0));
		float w = 0.95 * (1.0 - up * 0.7);
		float r = length(p.xz + (vec2(noise3(q * 0.7), noise3(q * 0.7 + 4.0)) - 0.5) * 0.6 * up);
		float body = 1.0 - smoothstep(0.0, w, r);
		float heat = body * (1.05 - up * 1.1) + (n - 0.5) * 0.9;
		heat *= smoothstep(0.0, 0.12, up);
		return vec2(0.0, clamp(heat, 0.0, 1.0));
	}
	if (kind == 4) { // glow: a soft emitting disc on the ground
		float r = length(p * vec3(1.0, 4.0, 1.0));
		float g = exp(-r * r * 3.0);
		return vec2(0.0, g * 0.45);
	}
	float grow = kind == 5 ? 0.45 + 0.5 * sqrt(age) : 0.72 + 0.26 * age;
	vec3 q = p * 2.1 + s + vec3(0.0, -age * 1.2, 0.0);
	vec3 warp = vec3(noise3(q * 0.9), noise3(q * 0.9 + 3.1), noise3(q * 0.9 + 7.7)) - 0.5;
	float n = fbm3(q + warp * 1.2);
	float r = length(p / grow);
	float d = smoothstep(1.0, 0.55, r + (0.5 - n) * (0.9 + 0.5 * age));
	float dense = kind == 1 ? 3.2 : (kind == 2 ? 1.6 : (kind == 5 ? 3.0 : 2.0));
	d *= dense * (1.0 - age * 0.55);
	float heat = 0.0;
	if (kind == 5) { // the blast's core: hot early, cooling outward
		heat = (1.0 - smoothstep(0.0, 0.8, r)) * (1.15 - age * 1.6) + (n - 0.5) * 0.5;
	}
	return vec2(d, clamp(heat, 0.0, 1.0));
}

vec3 albedo() {
	if (kind == 1) return vec3(0.16, 0.15, 0.14);
	if (kind == 2) return vec3(0.80, 0.68, 0.52);
	if (kind == 5) return vec3(0.24, 0.21, 0.18);
	return vec3(0.80, 0.79, 0.78);
}

void fragment() {
	mat4 to_obj = inverse(MODEL_MATRIX);
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 fwd = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 ro = (to_obj * vec4(world - fwd * 8.0, 1.0)).xyz;
	vec3 rd = normalize((to_obj * vec4(fwd, 0.0)).xyz);
	vec3 sun = normalize((to_obj * vec4(sun_dir, 0.0)).xyz);
	vec3 t0 = (-1.0 - ro) / rd;
	vec3 t1 = (1.0 - ro) / rd;
	vec3 tn = min(t0, t1);
	vec3 tf = max(t0, t1);
	float near = max(max(tn.x, tn.y), tn.z);
	float far = min(min(tf.x, tf.y), tf.z);
	const int STEPS = 56;
	float step_len = (far - near) / float(STEPS);
	vec3 col = vec3(0.0);
	float trans = 1.0;
	vec3 base = albedo();
	for (int i = 0; i < STEPS; i++) {
		vec3 p = ro + rd * (near + (float(i) + 0.5) * step_len);
		vec2 f = field(p);
		if (f.x > 0.001 || f.y > 0.01) {
			float shade = 0.0;
			for (int j = 1; j <= 4; j++) {
				shade += field(p + sun * 0.14 * float(j)).x;
			}
			float lit = exp(-shade * 0.14 * 4.5);
			vec3 c = (kind == 3 || kind == 4) ? vec3(0.0) : base * (sun_col * lit + sky_col);
			c += blackbody(f.y) * (kind == 3 ? 1.15 : (kind == 4 ? 0.7 : 2.0 * f.y));
			float glow = (kind == 3 || kind == 4) ? f.y * 2.2 : f.y * 0.3;
			float a = 1.0 - exp(-max(f.x, glow) * step_len * 3.0);
			col += trans * a * c;
			trans *= 1.0 - a;
			if (trans < 0.01) {
				break;
			}
		}
	}
	float alpha = 1.0 - trans;
	// The colours above are picked as screen (sRGB) values; the output is linear.
	ALBEDO = alpha > 0.0001 ? pow(clamp(col / alpha, 0.0, 1.0), vec3(2.2)) : vec3(0.0);
	ALPHA = alpha;
}
