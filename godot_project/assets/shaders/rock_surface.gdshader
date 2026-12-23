// Rock surface for the climbing walls, ledges and boulders (effects pass,
// 22 Dec 2026). Everything comes from code: the bedding lines, cracks,
// grain, moss and snow are built from ProceduralTextures' noise.
//
// - The kit's meshes have no UVs, so the pattern is projected in world
//   space: walls facing the camera use X/Y, side walls Z/Y, tops X/Z.
// - Carved cracks: a height field (bedding lines with a lip above each line
//   and a groove under it, plus vertical joints) drawn with parallax
//   occlusion mapping, so the cracks look cut into the rock.
// - The sun's light is traced through the same height field, so the lip of
//   a higher bed throws a soft shadow down into the crack under it.
// - The baked vertex shading from Blender is kept, tinted by the act's rock.
// - cover_mode draws the moss / snow surfaces of the kit instead.
// - Painted shading pass (22 Dec 2026): the sun and fill light in a few
//   soft steps, long brush strokes in place of fine grain, softer cracks and
//   colour flattened into patches, so the rock reads like the Forge
//   paintings. paint_amount 0 gives back the plain look.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 rock_tint : source_color = vec3(0.79, 0.54, 0.33);
uniform vec3 cover_color : source_color = vec3(0.31, 0.42, 0.22);
// Moss or snow settling on the rock's ledges and up-facing grooves (0..1).
uniform float cover_on_rock : hint_range(0.0, 1.0) = 0.25;
// 1 when the cover is snow: brighter, smoother, settles on every top.
uniform float cover_is_snow : hint_range(0.0, 1.0) = 0.0;
uniform bool cover_mode = false;

// R: crack cells (distance to a cell edge), G: broad fbm, B: grain, A: blotches.
uniform sampler2D rock_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// Pattern repeats every 1 / tex_scale metres.
uniform float tex_scale = 0.32;
// How deep the cracks are carved, in metres.
uniform float carve_depth = 0.2;
uniform float strata_per_metre = 1.55;
uniform float strata_strength : hint_range(0.0, 1.0) = 0.75;
uniform float crack_strength : hint_range(0.0, 1.0) = 0.85;
uniform float crack_width = 0.09;
// Graphics setting: parallax steps (0 = bump only) and shadow steps.
uniform int pom_steps = 24;
uniform int shadow_steps = 10;
uniform float shadow_softness = 4.0;
// Only lights brighter than this trace crack shadows (the sun, not the fill).
uniform float shadow_min_light = 0.8;
uniform float roughness_value = 0.92;
// Painted look (see painted.gdshaderinc).
uniform float paint_amount : hint_range(0.0, 1.0) = 1.0;
uniform float paint_steps = 3.0;
uniform float stroke_strength = 0.16;
// Long strokes run down the walls (big = longer).
uniform float stroke_length = 6.0;
uniform float paint_levels = 7.0;
// The rock colour of the act's painting, where it differs from the kit's
// (Act III's dark slate). paint_rock_mix 0 keeps the act's own colour.
uniform vec3 paint_rock_tint : source_color = vec3(0.3, 0.32, 0.38);
uniform float paint_rock_mix : hint_range(0.0, 1.0) = 0.0;
// Forge's painted rock texture (SurfaceTextures), used as light and dark
// only so each act keeps its own rock colour. detail_strength 0 = not used.
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.0;
// The texture's own average brightness, so it adds detail, not darkness.
uniform float detail_mean = 0.5;
uniform float detail_scale = 1.0;

#include "res://assets/shaders/painted.gdshaderinc"

varying vec3 v_wpos;
varying vec3 v_wnrm;
// Fragment to light(): where the parallax ray landed and the basis.
varying vec2 v_puv;
varying float v_ph;
varying vec3 v_t;
varying vec3 v_b;
varying vec3 v_n;
varying float v_trace;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Which bed (layer of sandstone) a height is in, and where in it (0..1).
vec2 bed_of(float y_m, float warp) {
	float y = y_m * strata_per_metre + (warp - 0.5) * 0.5;
	return vec2(floor(y), fract(y));
}

float strata(float y_m, float warp) {
	// 1 just above a bedding line, falling into a groove just under the
	// next line up, where the bed above overhangs it.
	float f = 1.0 - bed_of(y_m, warp).y;
	return smoothstep(0.0, 0.45, f) * (0.86 + 0.14 * f);
}

float rock_height(vec2 uv) {
	vec4 a = texture(rock_noise, uv);
	vec4 big = texture(rock_noise, uv * 0.22 + vec2(0.31, 0.77));
	// Joints run mostly up and down (cells stretched vertically) and only
	// in some places, not as a net over the whole face.
	float cells = texture(rock_noise, uv * vec2(0.7, 0.32) + vec2(0.37, 0.11)).r;
	float joints = smoothstep(0.52, 0.68, big.a);
	float h = mix(1.0, strata(uv.y / tex_scale, big.g), strata_strength);
	float crack = (1.0 - smoothstep(crack_width * 0.3, crack_width, cells)) * joints;
	h -= crack * crack_strength;
	h += (a.b - 0.5) * 0.07 + (a.g - 0.5) * 0.12;
	return clamp(h, 0.0, 1.0);
}

void fragment() {
	// The kit is double-sided (some faces are wound inward), like its
	// imported materials: light the side the camera sees.
	vec3 n = normalize(v_wnrm) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 an = abs(n);
	// Pick the projection: front (X/Y), side (Z/Y) or top (X/Z).
	vec3 t;
	vec3 b;
	vec2 uv;
	if (an.y > 0.72) {
		t = vec3(1.0, 0.0, 0.0);
		b = vec3(0.0, 0.0, -sign(n.y));
		uv = vec2(v_wpos.x, -v_wpos.z * sign(n.y)) * tex_scale;
	} else if (an.z >= an.x) {
		float s = n.z >= 0.0 ? 1.0 : -1.0;
		t = vec3(s, 0.0, 0.0);
		b = vec3(0.0, 1.0, 0.0);
		uv = vec2(v_wpos.x * s, v_wpos.y) * tex_scale;
	} else {
		float s = n.x >= 0.0 ? 1.0 : -1.0;
		t = vec3(0.0, 0.0, -s);
		b = vec3(0.0, 1.0, 0.0);
		uv = vec2(-v_wpos.z * s, v_wpos.y) * tex_scale;
	}
	// Fit the basis to the facet.
	t = normalize(t - n * dot(t, n));
	b = normalize(b - n * dot(b, n) - t * dot(b, t));

	vec3 view_w = normalize(CAMERA_POSITION_WORLD - v_wpos);
	vec3 v_ts = vec3(dot(view_w, t), dot(view_w, b), dot(view_w, n));
	float depth_uv = carve_depth * tex_scale;
	float h = 1.0;

	if (!cover_mode && pom_steps > 0 && an.y <= 0.72) {
		// Parallax occlusion: march into the rock until under the surface.
		float layer = 1.0 / float(pom_steps);
		vec2 duv = -v_ts.xy / max(v_ts.z, 0.2) * depth_uv * layer;
		float cur = 0.0;
		vec2 p = uv;
		float d = 1.0 - rock_height(p);
		vec2 prev_p = p;
		float prev_d = d;
		for (int i = 0; i < 64; i++) {
			if (i >= pom_steps || cur >= d) {
				break;
			}
			prev_p = p;
			prev_d = d - cur;
			p += duv;
			cur += layer;
			d = 1.0 - rock_height(p);
		}
		float after = d - cur;
		float w = after / (after - prev_d + 1e-5);
		uv = mix(p, prev_p, clamp(w, 0.0, 1.0));
	}
	bool top = an.y > 0.72;
	h = (cover_mode || top) ? 1.0 : rock_height(uv);

	// Normal from the height field.
	float e = 1.6 / 512.0;
	vec3 nw = n;
	if (!cover_mode && !top) {
		float hx = rock_height(uv + vec2(e, 0.0)) - rock_height(uv - vec2(e, 0.0));
		float hy = rock_height(uv + vec2(0.0, e)) - rock_height(uv - vec2(0.0, e));
		vec3 nts = normalize(vec3(-hx / (2.0 * e) * depth_uv, -hy / (2.0 * e) * depth_uv, 1.0));
		nw = normalize(t * nts.x + b * nts.y + n * nts.z);
	}

	vec4 tex = texture(rock_noise, uv * 0.35);
	float grain = texture(rock_noise, uv * 3.1 + vec2(0.5)).b;
	// Painted: fine grain gives way to long strokes.
	grain = mix(grain, 0.5 + (grain - 0.5) * 0.35, paint_amount);
	float stroke = paint_strokes(rock_noise, uv, top ? 1.6 : stroke_length);
	float stroke_k = mix(1.0, mix(1.0 - stroke_strength, 1.0 + stroke_strength, stroke), paint_amount);
	vec3 base = COLOR.rgb;
	// Painted: moss takes on some of the rock's warmth, as grass does in the
	// Act I painting, instead of a bright green.
	vec3 cover_col = mix(cover_color, rock_tint * 0.7, 0.4 * paint_amount * (1.0 - cover_is_snow));

	if (cover_mode) {
		// Moss: clumpy, darker in the hollows. Snow: soft drifts, a little sparkle.
		float clump = texture(rock_noise, uv * 1.7).a;
		vec3 moss = mix(cover_color, cover_color * 0.55 + vec3(0.42, 0.3, 0.16) * 0.6, 0.45 * paint_amount) * mix(0.72, 1.18, clump) * mix(0.9, 1.08, grain);
		vec3 snow = cover_color * mix(0.93, 1.04, clump);
		ALBEDO = paint_posterize(base * mix(moss, snow, cover_is_snow) * stroke_k, paint_levels, (stroke - 0.5) * 0.8, paint_amount * 0.8);
		ROUGHNESS = mix(0.98, 0.62, cover_is_snow);
		SPECULAR = mix(0.2, 0.45, cover_is_snow);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		v_trace = 0.0;
	} else {
		vec3 tint = mix(rock_tint, paint_rock_tint, paint_rock_mix * paint_amount);
		vec3 rock = tint * mix(0.86, 1.12, tex.g) * mix(0.9, 1.07, grain);
		// Each bed a slightly different shade, as in real sandstone.
		if (!top) {
			float bed = bed_of(uv.y / tex_scale, texture(rock_noise, uv * 0.22 + vec2(0.31, 0.77)).g).x;
			float k = fract(sin(bed * 12.9898) * 43758.5453);
			rock *= mix(0.9, 1.09, k);
		}
		rock *= stroke_k;
		if (detail_strength > 0.0) {
			float d = dot(texture(detail_tex, uv * detail_scale).rgb, vec3(0.299, 0.587, 0.114)) / max(detail_mean, 0.05);
			rock *= mix(1.0, clamp(d, 0.55, 1.45), detail_strength);
		}
		// Darker down in the cracks and grooves (softer when painted: the
		// paintings keep their darks for whole planes in shade).
		rock *= mix(mix(0.42, 0.62, paint_amount), 1.0, smoothstep(0.05, 0.85, h));
		vec3 col = base * rock;
		// Moss or snow on the ledges of the carved relief.
		float up = clamp(nw.y, 0.0, 1.0);
		float blotch = texture(rock_noise, uv * 0.9 + vec2(0.21, 0.63)).a;
		float moss_mask = smoothstep(0.55, 0.85, blotch + up * 0.35 + (1.0 - h) * 0.25) * cover_on_rock * (1.0 - cover_is_snow);
		float snow_mask = smoothstep(0.42, 0.7, up + (blotch - 0.5) * 0.5) * cover_on_rock * cover_is_snow;
		snow_mask += smoothstep(0.45, 0.8, n.y) * cover_is_snow;  // tops and slopes
		moss_mask = max(moss_mask, smoothstep(0.86, 0.98, n.y) * smoothstep(0.4, 0.7, blotch) * cover_on_rock * (1.0 - cover_is_snow));
		col = mix(col, base * cover_col * mix(0.75, 1.1, blotch), clamp(moss_mask, 0.0, 1.0));
		col = mix(col, cover_color * mix(0.92, 1.04, blotch), clamp(snow_mask, 0.0, 1.0));
		ALBEDO = paint_posterize(col, paint_levels, (stroke - 0.5) * 0.8, paint_amount * 0.8);
		ROUGHNESS = mix(roughness_value, 0.6, clamp(snow_mask, 0.0, 1.0));
		SPECULAR = 0.32;
		AO = mix(0.4, 1.0, smoothstep(0.0, 0.75, h));
		AO_LIGHT_AFFECT = 0.25;
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
		v_trace = (an.y <= 0.72 && shadow_steps > 0) ? 1.0 : 0.0;
	}
	v_puv = uv;
	v_ph = h;
	v_t = t;
	v_b = b;
	v_n = n;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float shade = 1.0;
	if (LIGHT_IS_DIRECTIONAL && v_trace > 0.5 && ndl > 0.0 && dot(LIGHT_COLOR, vec3(0.3333)) > shadow_min_light) {
		// Trace toward the sun through the height field: a higher lip
		// between here and the sun shades this spot.
		vec3 lw = normalize((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz);
		vec3 l_ts = vec3(dot(lw, v_t), dot(lw, v_b), dot(lw, v_n));
		if (l_ts.z > 0.02) {
			float depth_uv = carve_depth * tex_scale;
			float occ = 0.0;
			float step_h = (1.0 - v_ph) / float(max(shadow_steps, 1)) + 0.04;
			for (int i = 1; i <= 32; i++) {
				if (i > shadow_steps) {
					break;
				}
				float ray_h = v_ph + step_h * float(i);
				if (ray_h >= 1.0) {
					break;
				}
				// Grazing light would send the trace far across the face:
				// cap how far it reaches and fade the shadow out instead.
				vec2 p = v_puv + l_ts.xy / max(l_ts.z, 0.35) * depth_uv * step_h * float(i);
				float fade = 1.0 - float(i) / float(shadow_steps + 1);
				occ = max(occ, (rock_height(p) - ray_h) * shadow_softness * fade);
			}
			shade = 1.0 - clamp(occ, 0.0, 0.88) * smoothstep(0.05, 0.3, l_ts.z);
		}
	}
	// Burley-like diffuse with a touch of wrap, so faceted rock stays soft.
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.08) / 1.08, 0.0, 1.0);
	// Painted: the sun and fill in a few soft steps (lit, half-tone, shade).
	float lit = paint_diffuse(wrap * shade * ATTENUATION, LIGHT_IS_DIRECTIONAL, paint_amount, paint_steps);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	vec3 hv = normalize(VIEW + LIGHT);
	float gloss = 1.0 - ROUGHNESS;
	float sp = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), mix(8.0, 64.0, gloss)) * mix(0.02, 0.18, gloss) * mix(1.0, 0.5, paint_amount);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sp * ndl * shade * SPECULAR_AMOUNT;
}
