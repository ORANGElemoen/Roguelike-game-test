// The painted look's screen pass (painted shading pass, 22 Dec 2026).
// A quad that covers the screen in front of the camera, drawn first among
// the see-through things, so it reads the 3D view under it (opaque rock,
// trees, climber, lit haze) and paints over it. Snow, mist, the cloud sea
// and the HUD are drawn after it and stay as they are.
//
// 1. Brush blending: a Kuwahara filter. Around each pixel it looks at four
//    overlapping squares and keeps the mean colour of the calmest one, so
//    flat areas merge into patches of paint while edges stay sharp, as in
//    the Forge paintings. radius 0 skips it (Graphics: Low).
// 2. Colour of the shade and light: shadows lean towards the act's shadow
//    colour (plum in Act I, deep teal in II, slate blue in III), light
//    towards its light colour, keeping each pixel's brightness.
// 3. Painted distance: things far away fade into the act's haze colour as
//    flat layers, like the mesas and ranges in the paintings. The sky is
//    left alone.
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled, blend_mix;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// Kuwahara radius in pixels at 720p (spaced out on bigger windows).
uniform int radius = 3;
uniform float brush = 0.85;
uniform vec3 shadow_tint : source_color = vec3(0.36, 0.2, 0.3);
uniform vec3 light_tint : source_color = vec3(1.0, 0.86, 0.66);
uniform float shadow_amount : hint_range(0.0, 1.0) = 0.4;
uniform float light_amount : hint_range(0.0, 1.0) = 0.2;
uniform vec3 haze_color : source_color = vec3(0.86, 0.72, 0.66);
uniform float haze_amount : hint_range(0.0, 1.0) = 0.5;
uniform float haze_start = 18.0;
uniform float haze_end = 140.0;
// A little extra saturation, as the paintings are richer than the render.
uniform float vivid = 1.12;
// 0 turns the whole pass off (for before/after views).
uniform float enabled = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 kuwahara(vec2 uv, vec2 px, int r) {
	vec3 mean[4];
	vec3 sq[4];
	for (int k = 0; k < 4; k++) {
		mean[k] = vec3(0.0);
		sq[k] = vec3(0.0);
	}
	for (int j = -r; j <= r; j++) {
		for (int i = -r; i <= r; i++) {
			vec3 c = textureLod(screen_tex, uv + vec2(float(i), float(j)) * px, 0.0).rgb;
			vec3 c2 = c * c;
			if (i <= 0 && j <= 0) { mean[0] += c; sq[0] += c2; }
			if (i >= 0 && j <= 0) { mean[1] += c; sq[1] += c2; }
			if (i <= 0 && j >= 0) { mean[2] += c; sq[2] += c2; }
			if (i >= 0 && j >= 0) { mean[3] += c; sq[3] += c2; }
		}
	}
	float n = float((r + 1) * (r + 1));
	float best = 1e9;
	vec3 col = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec3 m = mean[k] / n;
		vec3 v = abs(sq[k] / n - m * m);
		float s = v.r + v.g + v.b;
		if (s < best) {
			best = s;
			col = m;
		}
	}
	return col;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 orig = textureLod(screen_tex, uv, 0.0).rgb;
	vec3 col = orig;
	if (enabled > 0.5) {
		// Brush size follows the window height, so 1080p looks like 720p:
		// the same number of samples, spaced further apart (cost stays flat).
		float scale = max(VIEWPORT_SIZE.y / 720.0, 1.0);
		int r = min(radius, 4);
		if (r > 0) {
			vec2 px = vec2(scale) / VIEWPORT_SIZE;
			col = mix(orig, kuwahara(uv, px, r), brush);
		}
		// Shade and light colour, keeping brightness.
		float l = luma(col);
		// Linear light: mid-tones sit near 0.2, so the shade is below ~0.25.
		float s = 1.0 - smoothstep(0.015, 0.25, l);
		float h = smoothstep(0.3, 0.9, l);
		vec3 st = shadow_tint * (l / max(luma(shadow_tint), 0.01));
		vec3 lt = light_tint * (l / max(luma(light_tint), 0.01));
		col = mix(col, st, s * shadow_amount);
		col = mix(col, lt, h * light_amount);
		// Richer colour.
		l = luma(col);
		col = max(mix(vec3(l), col, vivid), vec3(0.0));
		// Painted distance: flat layers of haze, never on the sky.
		float depth = textureLod(depth_tex, uv, 0.0).r;
		if (depth > 0.000001) {
			vec4 vp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, depth, 1.0);
			float z = -vp.z / vp.w;
			float f = smoothstep(haze_start, haze_end, z) * haze_amount;
			col = mix(col, haze_color * mix(0.85, 1.0, clamp(luma(col) * 1.6, 0.0, 1.0)), f);
		}
	}
	ALBEDO = col;
	ALPHA = 1.0;
}
