// Shared helpers for the painted look (painted shading pass, 22 Dec 2026).
// The aim is the Forge paintings: big flat planes of light and shade, soft
// edges between them, brush strokes instead of fine noise. Included by the
// rock, ground, bark and ice shaders; PaintedLook's screen pass does the
// colour of the shadows, the haze and the brush blending on top.

// Light in a few soft-edged steps instead of a smooth ramp, as a painter
// blocks in light, half-tone and shade. x is 0..1 (lit amount).
float paint_band(float x, float steps, float soft) {
	float s = clamp(x, 0.0, 1.0) * steps;
	float i = floor(s);
	float f = s - i;
	return clamp((i + smoothstep(0.5 - soft, 0.5 + soft, f)) / steps, 0.0, 1.0);
}

// The diffuse amount for one light: banded for the sun and fill (the
// directional lights), left smooth for lanterns and the headlamp so their
// pools of light do not ring.
float paint_diffuse(float lit, bool directional, float amount, float steps) {
	if (!directional || amount <= 0.0) {
		return lit;
	}
	return mix(lit, paint_band(lit, steps, 0.16), amount);
}

// Brush strokes: the shared noise stretched along the stroke direction, so
// a surface reads as long dabs of paint, not as grain. uv is the surface's
// projected position; along is the stretch (big = long strokes).
float paint_strokes(sampler2D noise, vec2 uv, float along) {
	float a = texture(noise, vec2(uv.x * 2.4, uv.y * 2.4 / along) + vec2(0.13, 0.71)).g;
	float b = texture(noise, vec2(uv.x * 5.1, uv.y * 5.1 / along) + vec2(0.57, 0.29)).g;
	return clamp(a * 0.65 + b * 0.35, 0.0, 1.0);
}

// Flattens a colour's value into a few patches (soft steps), keeping its
// hue, the way paint is laid down in a handful of mixed tones. jitter
// (from the strokes) keeps the steps from reading as contour lines.
vec3 paint_posterize(vec3 col, float levels, float jitter, float amount) {
	float v = max(max(col.r, col.g), col.b);
	if (v <= 0.0001 || amount <= 0.0) {
		return col;
	}
	float t = v * levels + jitter;
	float q = (floor(t) + smoothstep(0.3, 0.7, fract(t))) / levels;
	return col * mix(1.0, q / v, amount);
}
