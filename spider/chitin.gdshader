shader_type spatial;
// Cuticle. Pattern based on photos of Eratigena atrica. Coordinates in mm, local to the part.
render_mode cull_disabled;

#include "backlight.gdshaderinc"
#include "color.gdshaderinc"

// 0 leg, 1 carapace, 2 abdomen, 3 eye
uniform int part = 0;

varying vec3 local;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

vec3 leg_color(float s, float t) {
	vec3 dark = vec3(0.030, 0.014, 0.008);
	vec3 tan_brown = vec3(0.250, 0.110, 0.050);
	vec3 color = mix(dark, tan_brown, smoothstep(0.16, 0.56, s + 0.05 * (noise(local * 1.7) - 0.5)));
	color = mix(color, dark * 1.3, smoothstep(0.84, 0.97, s));
	// Dark joints and faint rings
	float joint = smoothstep(0.42, 0.20, t) * 0.4 + smoothstep(0.62, 0.86, t) * 0.4;
	float ring = smoothstep(0.2, 0.9, sin(s * 46.0)) * 0.22;
	return mix(color, dark, clamp(joint + ring, 0.0, 0.85));
}

vec3 carapace_color(vec3 p) {
	vec3 brown = vec3(0.105, 0.045, 0.020);
	vec3 pale = vec3(0.230, 0.115, 0.050);
	vec3 dark = vec3(0.020, 0.010, 0.006);
	float side = abs(p.y);
	vec3 color = mix(brown, pale, smoothstep(0.42, 0.10, side) * 0.8);
	float wave = 0.22 * sin(p.x * 3.2) + 0.25 * (noise(p * 2.5) - 0.5);
	float band = smoothstep(0.35, 0.65, side + wave * 0.4) * smoothstep(1.75, 1.2, side + wave);
	color = mix(color, dark, band * 0.85);
	// Grooves radiate from the centre.
	float ray = sin(atan(p.y, p.x + 0.9) * 10.0);
	color *= 1.0 - 0.30 * smoothstep(0.5, 1.0, ray) * smoothstep(0.4, 1.4, side);
	color = mix(color, dark, smoothstep(2.0, 3.6, p.x) * 0.55);
	return color;
}

vec3 abdomen_color(vec3 p) {
	vec3 dark = vec3(0.022, 0.015, 0.008);
	vec3 pale = vec3(0.125, 0.082, 0.036);
	float side = abs(p.y);
	float rough = noise(p * 2.2) - 0.5;
	// Chevrons pointing forward
	float row = fract((-p.x - side * 0.75) * 0.62 + rough * 0.75);
	float chevron = smoothstep(0.30, 0.42, row) * smoothstep(0.72, 0.58, row);
	chevron *= smoothstep(0.15, 0.5, side) * smoothstep(2.5, 1.5, side) * smoothstep(-0.6, -1.8, p.x);
	chevron *= smoothstep(0.22, 0.75, noise(p * 2.9 + 9.0)) * 1.2;
	vec3 color = mix(dark, pale, clamp(chevron, 0.0, 1.0));
	// Reddish cardiac stripe at the front
	float heart = smoothstep(0.45, 0.2, side) * smoothstep(-4.4, -3.2, p.x);
	color = mix(color, vec3(0.110, 0.050, 0.022), heart * 0.7);
	color = mix(color, pale * 0.8, smoothstep(0.66, 0.8, noise(p * 5.0)) * 0.45);
	return color;
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	float grain = noise(local * 9.0);
	vec3 color;
	float rough = 0.62;
	float shine = 0.35;
	if (part == 0) {
		color = leg_color(UV.x, UV.y);
	} else if (part == 1) {
		color = carapace_color(local);
		rough = 0.55;
	} else if (part == 2) {
		color = abdomen_color(local);
		rough = 0.85;
		shine = 0.2;
	} else {
		color = vec3(0.004);
		rough = 0.12;
		shine = 0.6;
	}
	ALBEDO = color * (0.72 + 0.56 * grain);
	ROUGHNESS = rough + 0.15 * (grain - 0.5);
	SPECULAR = shine;
	if (is_backlight(CAMERA_VISIBLE_LAYERS)) {
		// The rims catch the screen light directly. The top only gets what the room reflects.
		float edge = 1.0 - clamp(abs(NORMAL.z), 0.0, 1.0);
		float albedo = dot(ALBEDO, vec3(0.333));
		EMISSION = for_renderer(vec3(albedo * (0.22 + 0.8 * edge) + 0.08 * pow(edge, 4.0)));
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
	}
	ALBEDO = for_renderer(ALBEDO);
}
