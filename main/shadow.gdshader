shader_type canvas_item;
// Soft shadow: the higher the part is above the screen, the wider the penumbra.
render_mode blend_premul_alpha, unshaded;

uniform float pixels_per_mm = 4.2;
// Set by main.gd from the light energy.
uniform float strength = 0.245;

const float MAX_BLUR = 2.6; // mm
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// Phones: more samples cost frames there.
const int SEARCH = 16;
const int SAMPLES = 48;
#else
const int SEARCH = 48;
const int SAMPLES = 128;
#endif

vec2 spiral(int i, int count) {
	float r = sqrt((float(i) + 0.5) / float(count));
	float a = float(i) * 2.39996;
	return r * vec2(cos(a), sin(a));
}

void fragment() {
	vec2 to_uv = TEXTURE_PIXEL_SIZE * pixels_per_mm;
	float weight = 0.0;
	float height = 0.0;
	for (int i = 0; i < SEARCH; i++) {
		vec4 s = textureLod(TEXTURE, UV + spiral(i, SEARCH) * MAX_BLUR * to_uv, 0.0);
		float h = pow(s.r / max(s.a, 0.01), 2.2) * 16.0;
		weight += s.a;
		height += s.a * h;
	}
	float shade = 0.0;
	if (weight > 0.0) {
		float blur = clamp(0.12 + 0.24 * height / weight, 0.12, MAX_BLUR);
		for (int i = 0; i < SAMPLES; i++) {
			shade += textureLod(TEXTURE, UV + spiral(i, SAMPLES) * blur * to_uv, 0.0).a;
		}
		shade /= float(SAMPLES);
	}
	COLOR = vec4(0.0, 0.0, 0.0, shade * strength);
}
