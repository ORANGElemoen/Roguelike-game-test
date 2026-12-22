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

varying vec3 v_wpos;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = v_wpos.xz * tex_scale;
	vec4 big = texture(rock_noise, uv * 0.25);
	float grain = texture(rock_noise, uv * 6.0).b;
	float pebble = 1.0 - smoothstep(0.02, 0.06, texture(rock_noise, uv * 2.3 + vec2(0.4)).r);
	vec3 soil = ground_tint * mix(0.82, 1.12, big.g) * mix(0.85, 1.1, grain);
	soil = mix(soil, soil * 0.6, pebble * 0.6 * (1.0 - cover_is_snow));
	float patch = smoothstep(0.45, 0.7, big.a + (grain - 0.5) * 0.3) * cover_amount;
	vec3 cover = cover_color * mix(0.75, 1.15, grain);
	vec3 col = mix(soil, cover, patch * (1.0 - cover_is_snow));
	col = mix(col, ground_tint * mix(0.8, 1.04, smoothstep(0.2, 0.8, big.g)) * mix(0.96, 1.02, grain), cover_is_snow);
	ALBEDO = COLOR.rgb * col;
	ROUGHNESS = mix(0.97, 0.7, cover_is_snow);
	SPECULAR = mix(0.25, 0.5, cover_is_snow);
	// Snow glints: tiny bright specks that catch the sun.
	float glint = smoothstep(0.93, 0.99, texture(rock_noise, uv * 11.0 + vec2(0.13)).b) * cover_is_snow;
	ROUGHNESS = mix(ROUGHNESS, 0.15, glint);
}
