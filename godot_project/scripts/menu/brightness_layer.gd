class_name BrightnessLayer
extends CanvasLayer
## Screen brightness from the settings, over everything (map, climbs,
## menus): a full-screen gamma curve on what is already drawn, so blacks
## stay black and whites stay white while the darks and mids lift or sink.
## Hidden at 100% so it costs nothing then.

var _rect: ColorRect
var _mat: ShaderMaterial

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float brightness = 1.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	COLOR = vec4(pow(max(c, vec3(0.0)), vec3(1.0 / brightness)), 1.0);
}
"""


func _ready() -> void:
	layer = 120
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat
	add_child(_rect)
	GameSettings.on_changed = refresh
	refresh()


func _exit_tree() -> void:
	if GameSettings.on_changed == Callable(self, "refresh"):
		GameSettings.on_changed = Callable()


func refresh() -> void:
	var b := GameSettings.brightness
	_mat.set_shader_parameter("brightness", b)
	_rect.visible = not is_equal_approx(b, 1.0)
