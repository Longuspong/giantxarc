shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_always, shadows_disabled;
// Schlagschatten am Boden. Jeder liegt einen Hauch tiefer als der vorige: Wo sich zwei überlappen, zählt nur einer.

void fragment() {
	ALBEDO = vec3(0.70, 0.70, 0.78);
}
