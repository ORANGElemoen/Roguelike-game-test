shader_type spatial;
render_mode unshaded, cull_front;
// Ink outline for the climber (inverted hull), to match the line work of the concept art.
// Used as the next_pass of each climber material (see climber_style.gd).
uniform vec4 ink : source_color = vec4(0.06, 0.04, 0.04, 1.0);
uniform float width = 0.011;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = ink.rgb;
}
