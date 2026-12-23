shader_type spatial;
// A thin dark outline around Jeff (inverted hull), drawn on top of his own
// materials as material_overlay, so he stands out from every act's wall.
// The mesh is drawn again a little larger with its front faces culled, so
// only the rim of the bigger copy shows behind his silhouette.
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.11, 0.07, 0.05, 1.0);
uniform float width = 0.014;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
