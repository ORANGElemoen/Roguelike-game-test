class_name MenuSounds
extends RefCounted
## UI sounds for the menu's own controls (MenuPlaque, SettingSlider),
## played through the Audio autoload (AudioManager) on the SFX bus. The
## menu music comes from AudioDirector, which plays music/menu_theme while
## the main menu scene shows and no run is open.

const KEYS := {
	&"hover": ["sfx/ui_hover", -2.0, 0.05],
	&"click": ["sfx/ui_click", 0.0, 0.0],
	&"back": ["sfx/ui_back", 0.0, 0.0],
	&"save": ["sfx/ui_save", 0.0, 0.0],
	&"tick": ["sfx/ui_slider_tick", -4.0, 0.03],
}


static func play(key: StringName) -> void:
	if not KEYS.has(key):
		key = &"click"
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var audio := tree.root.get_node_or_null(^"Audio")
	if audio != null and audio.has_method("sfx"):
		var k: Array = KEYS[key]
		audio.call("sfx", k[0], 1.0, k[1], k[2])
