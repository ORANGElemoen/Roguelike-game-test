// Bark and wood grain made in code (effects pass, 22 Dec 2026): long ridges
// and furrows that run up the trunk, wrapped around it from the mesh's own
// axis, so the kit's pines and the code-grown trees share one look.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 bark_tint : source_color = vec3(0.38, 0.27, 0.19);
uniform sampler2D rock_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ridges = 7.0;
uniform float use_vertex_color = 1.0;
// Painted look (see painted.gdshaderinc).
uniform float paint_amount : hint_range(0.0, 1.0) = 1.0;
uniform float paint_steps = 3.0;
uniform float paint_levels = 7.0;

#include "res://assets/shaders/painted.gdshaderinc"

varying vec3 v_opos;

void vertex() {
	v_opos = VERTEX;
}

void fragment() {
	float ang = atan(v_opos.x, v_opos.z) / 6.2831853 + 0.5;
	vec2 uv = vec2(ang * ridges * 0.12, v_opos.y * 0.09);
	float warp = texture(rock_noise, uv * vec2(1.0, 0.4)).g;
	float furrow = texture(rock_noise, vec2(uv.x * 3.0 + warp * 0.3, uv.y * 0.6)).r;
	float ridge = smoothstep(0.02, 0.2, furrow);
	float grain = texture(rock_noise, vec2(uv.x * 9.0, uv.y * 1.5)).b;
	// Painted: shallower furrows, so a trunk reads as one dark stroke.
	vec3 col = bark_tint * mix(mix(0.45, 0.7, paint_amount), 1.0, ridge) * mix(0.85, 1.12, grain) * mix(0.9, 1.08, warp);
	ALBEDO = mix(vec3(1.0), COLOR.rgb, use_vertex_color) * col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	AO = mix(0.5, 1.0, ridge);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = normalize(vec3(0.5 + (grain - 0.5) * 0.25, 0.5, 1.0)) ;
	NORMAL_MAP_DEPTH = 0.6;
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
