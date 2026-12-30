shader_type canvas_item;
// The spider image is already multiplied by its alpha.
render_mode blend_premul_alpha, unshaded;

uniform bool lamp = true;
uniform float backlight = 0.0;
uniform sampler2D backlight_view : filter_linear, repeat_disable, hint_default_black;

void fragment() {
	vec4 body = texture(TEXTURE, UV);
	// Gaps in the alpha: the rim takes on colour and brightness of the window behind it.
	float gap = texture(backlight_view, UV).r * backlight;
	COLOR = vec4(lamp ? body.rgb : vec3(0.0), max(body.a - gap, 0.0));
}
