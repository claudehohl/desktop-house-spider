shader_type spatial;
render_mode cull_disabled, shadows_disabled;

#include "backlight.gdshaderinc"
#include "color.gdshaderinc"

void fragment() {
	vec3 dark = vec3(0.022, 0.013, 0.008);
	vec3 light = vec3(0.150, 0.090, 0.045);
	ALBEDO = mix(dark, light, UV.x * UV.x * 0.8 + 0.12 * UV.y);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	if (is_backlight(CAMERA_VISIBLE_LAYERS)) {
		// Thin tips let some screen light through.
		EMISSION = for_renderer(vec3(mix(0.012, 0.08, UV.y)));
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
	}
	ALBEDO = for_renderer(ALBEDO);
}
