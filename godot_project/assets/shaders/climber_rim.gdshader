shader_type spatial;
// A soft light around Jeff's outline, added on top of his own materials
// (material_overlay), so he stands out from every act's wall. ClimberRim
// sets the colour and strength per act.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float rim_power = 2.4;
uniform float rim_strength = 0.55;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	ALBEDO = rim_color.rgb * rim * rim_strength;
}
