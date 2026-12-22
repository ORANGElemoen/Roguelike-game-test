// The sea of cloud far below the climb (mountain scale pass, 22 Dec 2026).
// A flat sheet whose cover comes from drifting noise: thick against the
// mountain, breaking into gaps further out so the valley shows through.
// Lumps are shaded from a second, offset noise read, which reads as soft
// sunlit tops with shadowed hollows. Softens where it meets the rock.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.75, 0.78, 0.85);
uniform float layer = 0.0;
uniform float scale = 260.0;
uniform float drift = 0.004;
// Full cover within this distance of the mountain, gaps beyond.
uniform float solid_radius = 70.0;
uniform float gap_radius = 380.0;
// Far out the sheet melts into the horizon haze.
uniform vec3 haze : source_color = vec3(0.9, 0.85, 0.8);
uniform float haze_start = 60.0;
uniform float haze_end = 900.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz / (scale * (1.0 + layer * 0.6)) + vec2(TIME * drift, TIME * drift * 0.4) * (1.0 + layer);
	float n = texture(noise, p).r;
	float n2 = texture(noise, p * 2.7 + 0.31).r;
	float lump = n * 0.7 + n2 * 0.3;
	float d = length(v_world.xz);
	float cover = mix(0.25, 0.6, smoothstep(solid_radius, gap_radius, d)) + layer * 0.08;
	float a = smoothstep(cover - 0.15, cover + 0.3, lump);
	// Lit tops, shadowed hollows: compare with a read nudged towards the sun.
	float lit = clamp(0.75 + (lump - texture(noise, p + vec2(0.015, 0.01)).r) * 3.0, 0.0, 1.0);
	vec3 col = mix(shade, tint, lit);
	// Soften where the sheet passes through the rock.
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -v.z / v.w;
	float soft = clamp((scene_z - (-VERTEX.z)) / 4.0, 0.0, 1.0);
	col = mix(col, haze, smoothstep(haze_start, haze_end, length(VERTEX)) * 0.65);
	ALBEDO = col;
	ALPHA = a * soft * (layer > 0.5 ? 0.85 : 0.95);
}
