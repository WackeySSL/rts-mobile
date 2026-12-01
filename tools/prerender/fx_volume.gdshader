// The effect flipbooks' volume (ADR 0059 section 3, plan row P760), baked by bake_fx.gd on the
// buildings' rig. A puff of domain-warped value noise inside a sphere at `centre` (world) of
// `radius`, its edge eroded by the noise; a ray from the orthographic camera is marched through
// the sphere front to back, and each sample is lit by the rig's sun through a shadow march towards
// it, plus a sky term. Unshaded: the light is ours, so the frames are the same on every run.
// Integer-hash noise (no texture, no TIME); our own code (MIT).
shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled;

uniform vec3 centre = vec3(0.0);
uniform float radius = 1.0;
uniform float age = 0.0; // 0..1 of the life
uniform float seed = 0.0;
uniform float density = 2.0;
uniform vec3 albedo = vec3(0.6); // linear
uniform float erosion = 1.0;
uniform float noise_scale = 2.0;
uniform float warp = 1.0;
uniform float fade = 0.5;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); // towards the sun
uniform vec3 sun_light = vec3(1.0); // linear colour x energy
uniform vec3 sky_light = vec3(0.3);

const int STEPS = 64;
const int SHADOW_STEPS = 5;
const float BOUND = 1.6; // radii: where the noise can still reach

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
	float x00 = mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), u.x);
	float x10 = mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), u.x);
	float x01 = mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), u.x);
	float x11 = mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), u.x);
	return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}

float fbm(vec3 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * noise3(p);
		p = p * 2.07 + vec3(1.3, 7.1, 3.7);
		amp *= 0.5;
	}
	return sum;
}

// Extinction at world point `w`: the sphere eroded by warped noise that drifts up as it ages.
float extinction(vec3 w) {
	vec3 p = (w - centre) / radius;
	if (dot(p, p) > BOUND * BOUND) {
		return 0.0;
	}
	vec3 q = p * noise_scale + vec3(seed * 17.0, seed * 5.0 - age * 1.2, seed * 11.0);
	vec3 bend = vec3(noise3(q * 0.9), noise3(q * 0.9 + 3.1), noise3(q * 0.9 + 7.7)) - 0.5;
	float n = fbm(q + bend * warp);
	float edge = length(p) + (0.5 - n) * erosion;
	return smoothstep(1.0, 0.55, edge) * density * (1.0 - fade * age) / radius;
}

void fragment() {
	vec3 back = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	// The ray through this texel, clipped to the bound sphere.
	vec3 rel = back - centre;
	float along = dot(rel, dir);
	vec3 closest = rel - along * dir;
	float reach = BOUND * radius;
	float miss = reach * reach - dot(closest, closest);
	if (miss <= 0.0) {
		discard;
	}
	float half_chord = sqrt(miss);
	vec3 start = centre + closest - dir * half_chord;
	float step_len = 2.0 * half_chord / float(STEPS);
	vec3 sun = normalize(sun_dir);
	vec3 light = vec3(0.0);
	float through = 1.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 w = start + dir * ((float(i) + 0.5) * step_len);
		float k = extinction(w);
		if (k <= 0.0) {
			continue;
		}
		float shade = 0.0;
		for (int j = 1; j <= SHADOW_STEPS; j++) {
			shade += extinction(w + sun * (radius * 0.3 * float(j)));
		}
		vec3 lit = albedo * (sun_light * exp(-shade * radius * 0.3) + sky_light);
		float a = 1.0 - exp(-k * step_len);
		light += through * a * lit;
		through *= 1.0 - a;
		if (through < 0.004) {
			break;
		}
	}
	float alpha = 1.0 - through;
	ALBEDO = alpha > 0.0001 ? light / alpha : vec3(0.0);
	ALPHA = alpha;
}
