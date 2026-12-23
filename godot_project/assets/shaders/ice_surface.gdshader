// Painted ice and snow (painted shading pass, 22 Dec 2026), for the kit's
// icicles, seeps, ice blades, cornice ice and the snow caps of the far
// ranges. Modelled on the glacier walls in the Act II painting: teal ice
// in long vertical strokes, paler streaks where it catches the light, a
// cool glow in the shade instead of grey, and a hard painted highlight.
// Snow: soft white in broad strokes. Projected in world space (the kit has
// no UVs) and lit in soft steps like the rock (painted.gdshaderinc).
shader_type spatial;
render_mode cull_disabled;

uniform vec3 ice_color : source_color = vec3(0.45, 0.7, 0.88);
// 1 for snow, 0 for ice.
uniform float is_snow : hint_range(0.0, 1.0) = 0.0;
uniform float use_vertex_color = 1.0;
uniform sampler2D rock_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.55;
// How much the ice glows in its own colour in the shade.
uniform float glow = 0.1;
uniform float paint_amount : hint_range(0.0, 1.0) = 1.0;
uniform float paint_steps = 3.0;
uniform float paint_levels = 7.0;
// Forge's painted ice texture (SurfaceTextures), on ice only (not snow),
// as light and dark so the act keeps its ice colour. 0 = not used.
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.0;
uniform float detail_mean = 0.5;
uniform float detail_scale = 1.0;

#include "res://assets/shaders/painted.gdshaderinc"

varying vec3 v_wpos;
varying vec3 v_wnrm;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(v_wnrm) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 an = abs(n);
	vec2 uv;
	if (an.y > 0.7) {
		uv = v_wpos.xz;
	} else {
		uv = vec2(an.z >= an.x ? v_wpos.x : v_wpos.z, v_wpos.y);
	}
	uv *= tex_scale;
	// Ice runs in long vertical strokes; snow in broad soft ones.
	float stroke = paint_strokes(rock_noise, uv, mix(8.0, 1.8, is_snow));
	vec3 base = mix(vec3(1.0), COLOR.rgb, use_vertex_color) * ice_color;
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - v_wpos);
	float facing = clamp(dot(n, view_w), 0.0, 1.0);

	vec3 ice = base * mix(0.72, 1.18, stroke);
	if (detail_strength > 0.0) {
		float d = dot(texture(detail_tex, uv * detail_scale).rgb, vec3(0.299, 0.587, 0.114)) / max(detail_mean, 0.05);
		ice *= mix(1.0, clamp(d, 0.6, 1.4), detail_strength * (1.0 - is_snow));
	}
	// Pale streaks where the strokes run thick, as in the painting.
	vec3 pale = mix(base, vec3(0.88, 0.96, 1.0), 0.6);
	ice = mix(ice, pale, smoothstep(0.6, 0.8, stroke) * 0.55);
	// Rims catch the sky.
	ice = mix(ice, pale, pow(1.0 - facing, 2.5) * 0.45);
	vec3 snow = base * mix(0.9, 1.05, stroke);
	vec3 col = mix(ice, snow, is_snow);
	col = mix(base, col, paint_amount);
	ALBEDO = paint_posterize(col, paint_levels, (stroke - 0.5) * 0.8, paint_amount * 0.8);
	ROUGHNESS = mix(0.35, 0.8, is_snow);
	SPECULAR = 0.5;
	// Ice keeps its colour in the shade instead of going grey.
	EMISSION = base * base * glow * (1.0 - is_snow) * paint_amount;
}

void light() {
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.15) / 1.15, 0.0, 1.0);
	float lit = paint_diffuse(wrap * ATTENUATION, LIGHT_IS_DIRECTIONAL, paint_amount, paint_steps);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	// A hard painted highlight on ice, a soft sheen on snow.
	vec3 hv = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, hv), 0.0, 1.0);
	float hard = smoothstep(0.9, 0.96, nh) * 0.35;
	float soft = pow(nh, 24.0) * 0.08;
	float sp = mix(mix(pow(nh, 48.0) * 0.25, hard, paint_amount), soft, is_snow);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sp * clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
}
