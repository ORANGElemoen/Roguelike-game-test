class_name GraphicsQuality
extends RefCounted
## The Graphics setting (effects pass, 22 Dec 2026): how much of the heavy
## lighting and weather the game draws. Low suits weak laptops, High is the
## default and is meant for a card like an RTX 4050 on Forward+.
##
## Each level is a table of knobs read by ActMood (SSAO, SSIL, volumetric
## haze, soft sun shadows), SurfaceFX (crack depth steps and their shadows)
## WeatherFX (how many snowflakes, mist puffs and wind streaks) and
## PaintedLook (the brush size of the painted screen pass). apply()
## pushes the renderer-wide parts (shadow map size and filter, SSAO and
## volumetric fog resolution) to the RenderingServer.

enum Level { LOW, MEDIUM, HIGH }

const NAMES := ["Low", "Medium", "High"]
const DEFAULT := Level.HIGH

const KNOBS := {
	Level.LOW: {
		"shadow_size": 2048, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"sun_angle": 0.0, "ssao": false, "ssil": false, "volumetric": false,
		"pom_steps": 0, "pom_shadow_steps": 0, "particles": 0.4, "fog_volumes": false,
		"lantern_shadows": false, "paint_radius": 0,
	},
	Level.MEDIUM: {
		"shadow_size": 4096, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"sun_angle": 0.9, "ssao": true, "ssil": false, "volumetric": true,
		"pom_steps": 12, "pom_shadow_steps": 6, "particles": 0.7, "fog_volumes": true,
		"lantern_shadows": false, "paint_radius": 2,
	},
	Level.HIGH: {
		"shadow_size": 4096, "shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"sun_angle": 1.6, "ssao": true, "ssil": true, "volumetric": true,
		"pom_steps": 24, "pom_shadow_steps": 10, "particles": 1.0, "fog_volumes": true,
		"lantern_shadows": true, "paint_radius": 3,
	},
}


## Effects only the Forward+ renderer draws. On a PC that falls back to
## OpenGL (the Compatibility renderer) they are switched off here, so the
## climb never asks for them and the log stays clean.
const FORWARD_PLUS_ONLY := ["volumetric", "ssil", "fog_volumes"]

static var _forward_plus := -1


static func knobs(level: int = -1) -> Dictionary:
	if level < 0:
		GameSettings.ensure_loaded()
		level = GameSettings.graphics
	var k: Dictionary = KNOBS.get(clampi(level, 0, 2), KNOBS[DEFAULT])
	if not forward_plus():
		k = k.duplicate()
		for key in FORWARD_PLUS_ONLY:
			k[key] = false
	return k


## True on the Forward+ renderer (headless runs report it too).
static func forward_plus() -> bool:
	if _forward_plus < 0:
		_forward_plus = 1 if RenderingServer.get_current_rendering_method() == "forward_plus" else 0
	return _forward_plus == 1


static func knob(key: String, level: int = -1):
	return knobs(level)[key]


static func level_name(level: int) -> String:
	return NAMES[clampi(level, 0, 2)]


## Pushes the renderer-wide settings for [param level]. Harmless on the
## headless and Compatibility renderers, which ignore what they lack.
static func apply(level: int) -> void:
	var k := knobs(level)
	RenderingServer.directional_shadow_atlas_set_size(int(k["shadow_size"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(k["shadow_filter"]))
	RenderingServer.positional_soft_shadow_filter_set_quality(int(k["shadow_filter"]))
	if level >= Level.HIGH:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_volumetric_fog_volume_size(128, 96)
	else:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
