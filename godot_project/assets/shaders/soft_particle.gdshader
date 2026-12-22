// Soft round sprites for snow, mist and wind streaks (effects pass,
// 22 Dec 2026). Billboards facing the camera, faded by the particle colour's
// alpha, fading out near the camera and where they touch the rock (so mist
// never shows a hard edge against the wall). The sprite shape is drawn in
// code by WeatherFX.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D sprite : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float energy = 1.0;
uniform float soft_distance = 0.6;
uniform float near_fade = 0.8;
uniform bool billboard_y = false;

varying float v_view_z;

void vertex() {
	if (billboard_y) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
				vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	} else {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
	// Keep the particle's own scale (Particles put it in the instance transform).
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	v_view_z = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec4 s = texture(sprite, UV);
	float a = s.a * COLOR.a;
	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	float scene_z = -view.z / view.w;
	a *= clamp((scene_z - v_view_z) / soft_distance, 0.0, 1.0);
	a *= clamp((v_view_z - 0.3) / near_fade, 0.0, 1.0);
	ALBEDO = s.rgb * tint * COLOR.rgb * energy;
	ALPHA = a;
}
