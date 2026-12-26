class_name ProfileLook
extends RefCounted
## How a profile looks on the menus: a colour and a picture, both picked on
## the profile's Edit screen (ProfileEditPanel). The pictures are crops of
## the card and hazard art already in the game; each has a focus point so
## the square crop keeps the climber or the object in frame. The first
## twelve are open from the start; the last six open on the chalk line
## (ChalkLine, Stage 7).

## Profile colours, in the order the Edit screen offers them.
const COLORS: Array[Dictionary] = [
	{"id": "ember", "name": "Ember", "color": Color("d8692c")},
	{"id": "sandstone", "name": "Sandstone", "color": Color("e3b27c")},
	{"id": "gold", "name": "Gold", "color": Color("ecc66e")},
	{"id": "moss", "name": "Moss", "color": Color("9acb6c")},
	{"id": "glacier", "name": "Glacier", "color": Color("a9d4f0")},
	{"id": "sky", "name": "Sky", "color": Color("58ade0")},
	{"id": "heather", "name": "Heather", "color": Color("b48ad8")},
	{"id": "rose", "name": "Rose", "color": Color("e8798f")},
]

## The pictures: [id, name, art path, focus (0..1 across, 0..1 down)].
const AVATARS: Array[Dictionary] = [
	{"id": "brace", "name": "The Brace", "path": "res://assets/ui/cards/brace.webp", "focus": Vector2(0.45, 0.45)},
	{"id": "steady_hands", "name": "Steady Hands", "path": "res://assets/ui/cards/nerves_of_steel.webp", "focus": Vector2(0.3, 0.45)},
	{"id": "ledge_rest", "name": "Ledge Rest", "path": "res://assets/ui/cards/steady_breathing.webp", "focus": Vector2(0.45, 0.5)},
	{"id": "second_wind", "name": "Second Wind", "path": "res://assets/ui/cards/second_wind.webp", "focus": Vector2(0.45, 0.5)},
	{"id": "snow_step", "name": "Snow Step", "path": "res://assets/ui/cards/rest_step.webp", "focus": Vector2(0.45, 0.5)},
	{"id": "the_leap", "name": "The Leap", "path": "res://assets/ui/cards/dyno.webp", "focus": Vector2(0.4, 0.45)},
	{"id": "storm_line", "name": "Storm Line", "path": "res://assets/ui/hazards/storm_squall.webp", "focus": Vector2(0.4, 0.5)},
	{"id": "junes_watch", "name": "June's Watch", "path": "res://assets/ui/cards/summiteers_watch.webp", "focus": Vector2(0.55, 0.5)},
	{"id": "chalk_bag", "name": "Chalk Bag", "path": "res://assets/ui/cards/chalk_bag.webp", "focus": Vector2(0.38, 0.5)},
	{"id": "old_gloves", "name": "Old Gloves", "path": "res://assets/ui/cards/sticky_gloves.webp", "focus": Vector2(0.5, 0.5)},
	{"id": "crampons", "name": "Crampons", "path": "res://assets/ui/cards/precision_crampons.webp", "focus": Vector2(0.4, 0.5)},
	{"id": "carabiner", "name": "Carabiner", "path": "res://assets/ui/cards/bolt_anchor.webp", "focus": Vector2(0.5, 0.45)},
	# Opened on the chalk line (ChalkLine.STEPS).
	{"id": "rockfall", "name": "Rockfall", "path": "res://assets/ui/hazards/rockfall.webp", "focus": Vector2(0.5, 0.45)},
	{"id": "read_the_rock", "name": "Read the Rock", "path": "res://assets/ui/cards/read_the_rock.webp", "focus": Vector2(0.45, 0.45)},
	{"id": "cornice", "name": "The Cornice", "path": "res://assets/ui/hazards/cornice.webp", "focus": Vector2(0.5, 0.45)},
	{"id": "the_crux", "name": "The Crux", "path": "res://assets/ui/cards/crux_master.webp", "focus": Vector2(0.45, 0.45)},
	{"id": "spindrift", "name": "Spindrift", "path": "res://assets/ui/hazards/spindrift.webp", "focus": Vector2(0.5, 0.5)},
	{"id": "thin_air", "name": "Thin Air", "path": "res://assets/ui/hazards/altitude.webp", "focus": Vector2(0.5, 0.45)},
]
## How many pictures are open from the start.
const OPEN_AVATARS := 12

const NAME_MAX := 18

static var _textures: Dictionary = {}


## Each new profile starts on its own colour and picture (Profile 1 Ember
## and The Brace, Profile 2 Glacier and Snow Step, ...).
static func default_color(n: int) -> int:
	return [0, 4, 3, 6][(n - 1) % 4]


static func default_avatar(n: int) -> int:
	return [0, 4, 2, 5][(n - 1) % 4]


static func color_of(index: int) -> Color:
	return COLORS[clampi(index, 0, COLORS.size() - 1)].color


static func color_name(index: int) -> String:
	return COLORS[clampi(index, 0, COLORS.size() - 1)].name


static func avatar_index(id: String) -> int:
	for i in AVATARS.size():
		if AVATARS[i].id == id:
			return i
	return -1


## Whether picture [param index] is open for [param profile]: the first
## twelve always, the rest once the chalk line reaches them.
static func avatar_open(index: int, profile: PlayerProfile) -> bool:
	if index < 0 or index >= AVATARS.size():
		return false
	var at := ChalkLine.picture_at(String(AVATARS[index].id))
	return at <= 0 or ChalkLine.opened(profile, "picture", String(AVATARS[index].id))


static func avatar_name(index: int) -> String:
	return AVATARS[clampi(index, 0, AVATARS.size() - 1)].name


static func texture(index: int) -> Texture2D:
	var a: Dictionary = AVATARS[clampi(index, 0, AVATARS.size() - 1)]
	if not _textures.has(a.id):
		_textures[a.id] = load(a.path) if ResourceLoader.exists(a.path) else null
	return _textures[a.id]


## The square part of the art that the picture shows.
static func crop(index: int, tex: Texture2D) -> Rect2:
	var a: Dictionary = AVATARS[clampi(index, 0, AVATARS.size() - 1)]
	var sz := tex.get_size()
	var side := minf(sz.x, sz.y)
	var f: Vector2 = a.focus
	var x := clampf(f.x * sz.x - side * 0.5, 0.0, sz.x - side)
	var y := clampf(f.y * sz.y - side * 0.5, 0.0, sz.y - side)
	return Rect2(x, y, side, side)


## Draws picture [param index] in [param rect] with a frame in [param color].
## [param lit]: the frame glows (focused or picked).
static func draw_avatar(ci: CanvasItem, rect: Rect2, index: int, color: Color, lit: bool = false) -> void:
	var frame := maxf(3.0, rect.size.x * 0.06)
	if lit:
		ci.draw_rect(rect.grow(frame + 3), Color(UIStyle.GOLD, 0.5))
	ci.draw_rect(rect.grow(frame + 1), UIStyle.INK)
	ci.draw_rect(rect.grow(frame), color)
	var tex := texture(index)
	if tex != null:
		ci.draw_texture_rect_region(tex, rect, crop(index, tex))
	else:
		ci.draw_rect(rect, UIStyle.EARTH)
	ci.draw_rect(rect, Color(0, 0, 0, 0.35), false, 1.0)


## A name typed by the player, tidied: trimmed, one line, at most NAME_MAX.
static func clean_name(text: String) -> String:
	var t := text.replace("\n", " ").replace("\t", " ").strip_edges()
	while t.contains("  "):
		t = t.replace("  ", " ")
	return t.substr(0, NAME_MAX)
