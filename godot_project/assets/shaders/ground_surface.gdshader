// Ground around the wall (effects pass, 22 Dec 2026): the kit's ground keeps
// its baked shading and act colour, with code-made detail on top: soil and
// pebble grain, patches of grass or moss (cover), and on the snowy acts soft
// drifts with a little sparkle. Projected from above, since the kit has no UVs.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 ground_tint : source_color = vec3(0.55, 0.36, 0.24);
uniform vec3 cover_color : source_color = vec3(0.31, 0.42, 0.22);
uniform float cover_amount : hint_range(0.0, 1.0) = 0.35;
uniform float cover_is_snow : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D rock_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.18;
// Painted look (see painted.gdshaderinc).
uniform float paint_amount : hint_range(0.0, 1.0) = 1.0;
uniform float paint_steps = 3.0;
uniform float paint_levels = 7.0;

#include "res://assets/shaders/painted.gdshaderinc"

varying vec3 v_wpos;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = v_wpos.xz * tex_scale;
	vec4 big = texture(rock_noise, uv * 0.25);
	float grain = texture(rock_noise, uv * 6.0).b;
	grain = mix(grain, 0.5 + (grain - 0.5) * 0.35, paint_amount);
	// Brush strokes along the slope.
	float stroke = paint_strokes(rock_noise, uv, 3.0);
	float pebble = 1.0 - smoothstep(0.02, 0.06, texture(rock_noise, uv * 2.3 + vec2(0.4)).r);
	vec3 soil = ground_tint * mix(0.82, 1.12, big.g) * mix(0.85, 1.1, grain);
	soil = mix(soil, soil * 0.6, pebble * 0.6 * (1.0 - cover_is_snow));
	float patch = smoothstep(0.45, 0.7, big.a + (grain - 0.5) * 0.3) * cover_amount;
	// Painted: grass leans to the warm ochre of the paintings.
	vec3 cover = mix(cover_color, cover_color * 0.55 + vec3(0.42, 0.3, 0.16) * 0.6, 0.45 * paint_amount) * mix(0.75, 1.15, grain);
	vec3 col = mix(soil, cover, patch * (1.0 - cover_is_snow));
	col = mix(col, ground_tint * mix(0.8, 1.04, smoothstep(0.2, 0.8, big.g)) * mix(0.96, 1.02, grain), cover_is_snow);
	col *= mix(1.0, mix(0.86, 1.14, stroke), paint_amount);
	ALBEDO = paint_posterize(COLOR.rgb * col, paint_levels, (stroke - 0.5) * 0.8, paint_amount * 0.8);
	ROUGHNESS = mix(0.97, 0.7, cover_is_snow);
	SPECULAR = mix(0.25, 0.5, cover_is_snow);
	// Snow glints: tiny bright specks that catch the sun.
	float glint = smoothstep(0.93, 0.99, texture(rock_noise, uv * 11.0 + vec2(0.13)).b) * cover_is_snow;
	ROUGHNESS = mix(ROUGHNESS, 0.15, glint);
}

void light() {
	// Painted: the sun and fill in a few soft steps (painted.gdshaderinc).
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.08) / 1.08, 0.0, 1.0);
	float lit = paint_diffuse(wrap * ATTENUATION, LIGHT_IS_DIRECTIONAL, paint_amount, paint_steps);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	vec3 hv = normalize(VIEW + LIGHT);
	float gloss = 1.0 - ROUGHNESS;
	float sp = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), mix(8.0, 96.0, gloss)) * mix(0.02, 0.3, gloss);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sp * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * SPECULAR_AMOUNT;
}
