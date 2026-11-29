// SPIKE (FX1, not for merge): route A's smoke, soot, dust and steam. A billowy puff of domain-
// warped value noise, shaded from the scene's sun (upper right, as the baked buildings' light) with
// a fake normal from the puff's sphere and the noise gradient. The vertex colour carries the quad:
// r = code / 8, g = age 0..1, b = look seed, a = alpha. Our own code; no texture is read.
shader_type canvas_item;
render_mode blend_mix;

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

void fragment() {
	int code = int(COLOR.r * 8.0 + 0.5);
	float age = COLOR.g;
	float seed = COLOR.b * 37.0;
	float alpha = COLOR.a;
	vec2 uv = UV * 2.0 - 1.0;
	uv.y = -uv.y; // y up
	vec2 q = uv * 1.05 + vec2(seed, seed * 1.37);
	vec2 warp = vec2(vnoise(q * 1.3 + vec2(0.0, now * 0.25)), vnoise(q * 1.3 + vec2(5.2, 1.3) - now * 0.2));
	vec2 p = q + 0.45 * warp + vec2(0.0, -age * 0.9);
	// Billows: a coarse lobe field (two octaves) for the form, fine noise only at the edge.
	float lobes = 0.6 * vnoise(p * 2.8) + 0.4 * vnoise(p * 5.6 + 3.7);
	float fine = fbm(p * 3.0);
	float r = length(uv * vec2(1.0, 1.1));
	float edge = r + (0.5 - lobes) * (0.75 + 0.5 * age) + (0.5 - fine) * (0.3 + 0.4 * age);
	float density = smoothstep(0.98, 0.5, edge) * smoothstep(1.0, 0.78, r);
	float e = 0.08;
	float lx = 0.6 * vnoise((p + vec2(e, 0.0)) * 2.8) + 0.4 * vnoise((p + vec2(e, 0.0)) * 5.6 + 3.7);
	float ly = 0.6 * vnoise((p + vec2(0.0, e)) * 2.8) + 0.4 * vnoise((p + vec2(0.0, e)) * 5.6 + 3.7);
	float sphere = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));
	vec3 normal = normalize(vec3(uv.x + (lobes - lx) * 3.2, uv.y + (lobes - ly) * 3.2, sphere + 0.25));
	vec3 sun = normalize(vec3(0.55, 0.6, 0.58));
	float lit = clamp(dot(normal, sun) * 0.9 + 0.1, 0.0, 1.0);
	float hollow = 0.75 + 0.25 * smoothstep(0.3, 0.7, lobes);
	vec3 light;
	vec3 dark;
	float thick = 0.85;
	if (code == 2) { // soot: black, dense, a little brown in the light
		light = vec3(0.30, 0.27, 0.24);
		dark = vec3(0.05, 0.05, 0.05);
		thick = 1.0;
	} else if (code == 3) { // dust: the ground's ochre
		light = vec3(0.78, 0.70, 0.55);
		dark = vec3(0.36, 0.31, 0.24);
		thick = 0.8;
	} else if (code == 7) { // steam: white, thin
		light = vec3(0.97, 0.97, 0.99);
		dark = vec3(0.62, 0.65, 0.70);
		thick = 0.6;
	} else if (code == 6) { // a blast's smoke (route A draws its fire in the add item)
		light = vec3(0.42, 0.38, 0.34);
		dark = vec3(0.10, 0.09, 0.08);
	} else { // smoke: grey
		light = vec3(0.80, 0.79, 0.77);
		dark = vec3(0.32, 0.32, 0.34);
	}
	vec3 col = mix(dark, light, lit * hollow);
	COLOR = vec4(col, density * alpha * thick);
}
