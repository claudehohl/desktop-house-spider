shader_type spatial;
// Flattens the part along the light onto the screen plane. Red holds the height above it.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "color.gdshaderinc"

uniform vec2 offset_per_height = vec2(0.4, -0.5);

varying float height;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = max(world.z, 0.0);
	world.xy += offset_per_height * height;
	// Low parts come first, so the shadow stays sharp at the feet.
	world.z = -height * 0.1;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	ALBEDO = for_renderer(vec3(height / 16.0));
}
