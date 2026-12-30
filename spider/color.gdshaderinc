// The colours in the shaders are linear. The OpenGL renderer, used on phones, expects sRGB in ALBEDO
// and EMISSION. Without this, the spider is nearly black there.
vec3 for_renderer(vec3 linear) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(1.055 * pow(linear, vec3(1.0 / 2.4)) - 0.055, 12.92 * linear, lessThan(linear, vec3(0.0031308)));
#else
	return linear;
#endif
}
