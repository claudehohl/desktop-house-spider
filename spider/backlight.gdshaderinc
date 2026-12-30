// The backlight picture shows only the light of the screen, which comes from behind. EMISSION then
// holds the share of screen light that the spot reflects to the viewer. composite.gdshader turns
// it into alpha. The layer must match LAYER_BACKLIGHT in body.gd.
bool is_backlight(uint camera_layers) {
	return (camera_layers & 4u) != 0u;
}
