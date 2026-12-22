// Leaves, ferns and vines on flat cards cut out with an alpha mask
// (effects pass, 22 Dec 2026). The mask and colours are drawn in code by
// FoliageKit. Light passes through a little from behind, and the cards sway
// in the wind (WeatherFX sets wind_strength during gusts).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut = 0.5;
uniform float sway = 0.04;
uniform float wind_strength = 1.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Tips move more than roots: UV.y is 0 at the tip, 1 at the root.
	float k = (1.0 - UV.y) * sway * wind_strength;
	VERTEX.x += sin(TIME * 1.7 + w.x * 0.9 + w.y * 0.6) * k;
	VERTEX.z += cos(TIME * 1.3 + w.z * 0.8) * k * 0.6;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	ALBEDO = t.rgb * tint * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = t.rgb * tint * 0.35;
}
