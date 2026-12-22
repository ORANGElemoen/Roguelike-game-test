class_name ScreenArt
extends RefCounted
## Full-screen paintings: the three act backdrops, the loading pictures and
## the key art. Like every ArtSlots picture they drop in by file name: save
## the painting under one of the names below (.webp, .png or .jpg) and it
## shows the next time the game starts. With no file the screen keeps what it
## had before (the 3D map behind the dimmed screens, the menu painting on the
## loading screen), so nothing is ever blank.
##
## Where they show:
##   act backdrops   behind the trader and event screens in that act, and on
##                   the loading screen before a climb in that act
##   loading, key art   the loading screen when a run starts or a save loads
##                   (taking turns). A tall (portrait) picture stands whole in a
##                   frame on the right, over the starting act's backdrop
##   end_summit / end_fall (panels/)   behind the Success / Failed screen
##
## Names (folder screens/, or panels/ next to the map stop pictures):
##   act1_backdrop, act2_backdrop, act3_backdrop
##   loading_canyon, loading_1 ... loading_6
##   key_art

const FOLDERS := ["screens", "panels"]
const LOADING_NAMES := ["loading_canyon", "loading", "loading_1", "loading_2", "loading_3", "loading_4", "loading_5", "loading_6"]
## The main menu's painting, the loading screen's last fallback.
const MENU_LAYERS := ["sky", "massif", "forest", "crag"]


## The painting for act [param act] (0 to 2), or null.
static func act_backdrop(act: int) -> Texture2D:
	if act < 0:
		return null
	var n := act + 1
	return _find(["act%d_backdrop" % n, "act_%d_backdrop" % n, "backdrop_act%d" % n, "act%d" % n])


## Every loading picture that is saved, in name order.
static func loading_pictures() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for n in LOADING_NAMES:
		var t := _find([n])
		if t != null and t not in out:
			out.append(t)
	return out


static func key_art() -> Texture2D:
	return _find(["key_art", "keyart"])


## The Success or Failed painting, or null.
static func end_picture(won: bool) -> Texture2D:
	return _find(["end_summit" if won else "end_fall"])


## The main menu's layers (sky first), for drawing the menu painting flat.
static func menu_layers() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for n in MENU_LAYERS:
		var t := ArtSlots.texture("menu", [n])
		if t != null:
			out.append(t)
	return out


static func _find(names: Array) -> Texture2D:
	for folder in FOLDERS:
		var t := ArtSlots.texture(folder, names)
		if t != null:
			return t
	return null


## Draws [param tex] over the whole of [param rect] (cropped to cover it),
## at [param alpha], then darkens it by [param shade] with a soft vignette so
## a panel in front stays easy to read. [param focus_y] picks which part
## stays when the top or bottom is cropped (0 top, 1 bottom).
static func draw_backdrop(ci: CanvasItem, tex: Texture2D, rect: Rect2, alpha: float = 1.0, shade: float = 0.5, focus_y: float = 0.45) -> void:
	var ts := tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var src_size := rect.size / k
	var src := Rect2(Vector2((ts.x - src_size.x) * 0.5, (ts.y - src_size.y) * focus_y), src_size)
	ci.draw_texture_rect_region(tex, rect, src, Color(1, 1, 1, alpha))
	if shade > 0.0:
		ci.draw_rect(rect, Color(0.05, 0.03, 0.03, shade * alpha))
	# Vignette: top and bottom bands fade to dark.
	var band := rect.size.y * 0.28
	UIStyle.draw_vgradient(ci, Rect2(rect.position, Vector2(rect.size.x, band)), Color(0.04, 0.02, 0.02, 0.55 * alpha), Color(0.04, 0.02, 0.02, 0.0))
	UIStyle.draw_vgradient(ci, Rect2(Vector2(rect.position.x, rect.end.y - band), Vector2(rect.size.x, band)), Color(0.04, 0.02, 0.02, 0.0), Color(0.04, 0.02, 0.02, 0.65 * alpha))
