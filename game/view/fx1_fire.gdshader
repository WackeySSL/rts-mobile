// SPIKE (FX1, not for merge): route A's fire, glow and blast fireball, drawn additive. Fire is
// domain-warped value noise rising on match time through a blackbody ramp (white-yellow core,
// orange, deep red, gone). The vertex colour carries the quad: r = code / 8, g = age 0..1,
// b = look seed, a = alpha (here the intensity). Our own code; no texture is read.
shader_type canvas_item;
render_mode blend_add;

uniform float now = 0.0;

// An integer lattice hash (GLES3 has uint): no axis streaks, no sin() precision trouble.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = q.x * 1664525u + q.y * 1013904223u + 374761393u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return float(h) * (1.0 / 4294967295.0);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x);
	float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x);
	return mix(a, b, u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return sum;
}

// Heat 0..1 to light: deep red, orange, yellow, white-yellow.
vec3 blackbody(float heat) {
	vec3 c = mix(vec3(0.0), vec3(0.55, 0.06, 0.01), smoothstep(0.05, 0.3, heat));
	c = mix(c, vec3(1.0, 0.38, 0.05), smoothstep(0.3, 0.55, heat));
	c = mix(c, vec3(1.0, 0.78, 0.30), smoothstep(0.55, 0.8, heat));
	c = mix(c, vec3(1.0, 0.97, 0.85), smoothstep(0.8, 1.0, heat));
	return c;
}

void fragment() {
	int code = int(COLOR.r * 8.0 + 0.5);
	float age = COLOR.g;
	float seed = COLOR.b * 37.0;
	float alpha = COLOR.a;
	vec2 uv = UV * 2.0 - 1.0;
	float up = 1.0 - UV.y; // 0 at the foot, 1 at the top
	vec3 col = vec3(0.0);
	if (code == 4) { // fire
		vec2 q = vec2(uv.x * 2.2 + seed, up * 1.8 - now * 2.4);
		vec2 warp = vec2(fbm(q * 1.3 + vec2(now * 0.7, 0.0)), fbm(q + vec2(3.1, -now * 1.1)));
		float n = fbm(q + 1.4 * warp);
		float width = 0.95 * (1.0 - up * 0.75);
		float body = 1.0 - smoothstep(0.0, width, abs(uv.x + (warp.x - 0.5) * 0.5 * up));
		float heat = body * (1.2 - up * 1.4) + (n - 0.5) * 0.9 * (1.0 - up * 0.5);
		// A soft, round foot: the base is an ellipse seen from above, lowest in the middle.
		float base = 0.02 + 0.16 * uv.x * uv.x;
		heat *= smoothstep(base, base + 0.12, up);
		col = blackbody(clamp(heat, 0.0, 1.0)) * smoothstep(0.08, 0.3, heat);
	} else if (code == 5) { // glow on the ground and walls
		float r = length(uv * vec2(1.0, 1.6));
		float flicker = 0.85 + 0.15 * vnoise(vec2(now * 6.0, seed));
		col = vec3(1.0, 0.42, 0.10) * exp(-r * r * 3.2) * 0.55 * flicker;
	} else { // blast: a fireball that swells, cools from white to red and breaks up
		float r = length(uv);
		vec2 q = uv * 2.4 + vec2(seed, -age * 2.0);
		float n = fbm(q + fbm(q * 1.7) * 1.2);
		float radius = 0.35 + 0.55 * sqrt(age);
		float body = 1.0 - smoothstep(radius * 0.4, radius, r + (0.5 - n) * 0.5);
		float heat = body * (1.05 - age * 1.1) + (n - 0.5) * 0.4;
		col = blackbody(clamp(heat, 0.0, 1.0)) * smoothstep(0.05, 0.25, heat);
	}
	COLOR = vec4(col * alpha, 1.0);
}
