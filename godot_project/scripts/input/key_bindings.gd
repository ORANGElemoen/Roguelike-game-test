class_name KeyBindings
extends RefCounted
## Key rebinding (v0.2). Every screen in the game reads the standard keys
## (D for the deck, Q to Y for the cards ...), so a binding is a
## translation: the key the player chose is played back as the standard
## key by the KeyRemap autoload, before any screen sees it. A standard key
## that was moved to another action and isn't bound to anything else does
## nothing, so moving S away from the safer route really frees it.
##
## Arrows, Enter, Esc, Tab, Home, the numbers and the F keys can't be
## rebound, so menus always work. Bindings are kept in settings.cfg under
## [keys] (GameSettings loads and saves them). Settings → Controls changes
## them (ControlsPanel).

## Actions players can rebind, in the order Settings → Controls lists
## them: [id, name shown, standard key].
const ACTIONS: Array = [
	[&"card_1", "Card 1", KEY_Q],
	[&"card_2", "Card 2", KEY_W],
	[&"card_3", "Card 3", KEY_E],
	[&"card_4", "Card 4 (and June's pages in Progress)", KEY_R],
	[&"card_5", "Card 5", KEY_T],
	[&"card_6", "Card 6", KEY_Y],
	[&"safer", "Safer route (and Show stats)", KEY_S],
	[&"drop", "Drop a card for Stamina", KEY_C],
	[&"stakes", "Raise the stakes (before a climb)", KEY_B],
	[&"deck", "Deck", KEY_D],
	[&"skip", "Skip to the next choice", KEY_F],
	[&"speed", "Playback speed", KEY_SPACE],
	[&"panels", "Hide or show the side panels", KEY_H],
	[&"target", "Points target", KEY_P],
	[&"new_run", "New expedition (on the map)", KEY_N],
	[&"bigger", "Bigger picture (How to play)", KEY_V],
	[&"tips_off", "Tips off (guided climb)", KEY_X],
	[&"map", "Look at the map (during a climb)", KEY_M],
	[&"upgrades", "View upgrades (in the deck)", KEY_U],
]

## What those keys do in v0.3, where a pitch is played in turns. Actions
## v0.3 doesn't have (dropping cards, stakes, skipping, the points target,
## a sixth card key) aren't listed in Settings → Controls.
const PITCH_NAMES := {
	&"card_1": "Card 1", &"card_2": "Card 2", &"card_3": "Card 3",
	&"card_4": "Card 4 (and June's pages in Progress)", &"card_5": "Card 5",
	&"speed": "End turn",
	&"panels": "Show a good line (and Past runs in Progress)",
	&"safer": "Skip a reward (and Show stats)",
	&"deck": "Your deck",
	&"map": "Look at the map (during a climb)",
	&"upgrades": "View upgrades (in the deck)",
	&"new_run": "New expedition (on the map)",
	&"bigger": "Bigger picture (How to play)",
	&"tips_off": "Tips off (guided climb)",
}


## The rows of Settings → Controls: [action, what it does, standard key].
static func listed() -> Array:
	if not ExpeditionGame.use_pitch:
		return ACTIONS
	var out: Array = []
	for id in PITCH_NAMES:
		out.append([id, PITCH_NAMES[id], standard_key(id)])
	return out


## Keys that stay as they are so menus can always be worked.
const FIXED: Array[Key] = [
	KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE,
	KEY_TAB, KEY_HOME, KEY_BACKSPACE, KEY_DELETE,
	KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9,
	KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12,
]

## The card keys in hand order (the standard ones).
const CARD_KEYS: Array[Key] = [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y]

## Settings → Controls sets this while it waits for the player's new key,
## so KeyRemap lets every key through.
static var listening: bool = false
## action id -> the key the player chose (only actions that differ).
static var custom: Dictionary = {}
## Built from [member custom]: chosen key -> standard key, and standard
## keys that were moved away and now do nothing.
static var _to_standard: Dictionary = {}
static var _freed: Dictionary = {}


static func standard_key(action: StringName) -> Key:
	for a in ACTIONS:
		if a[0] == action:
			return a[2]
	return KEY_NONE


static func action_name(action: StringName) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return a[1]
	return String(action)


## The key that does [param action] now.
static func key_for(action: StringName) -> Key:
	return custom.get(action, standard_key(action))


## The key that does what [param standard] does by default, e.g. the
## player's deck key for KEY_D. Unknown keys come back as they are.
static func current(standard: Key) -> Key:
	for a in ACTIONS:
		if a[2] == standard:
			return key_for(a[0])
	return standard


## The current key's name for hints: label(KEY_D) is "D", or "G" once the
## deck is on G.
static func label(standard: Key) -> String:
	return key_name(current(standard))


static func key_name(k: Key) -> String:
	if k == KEY_SPACE:
		return "Space"
	return OS.get_keycode_string(k)


static func is_fixed(k: Key) -> bool:
	return k in FIXED


## What a pressed key should do: the standard key to play back (the same
## key when nothing changes), or KEY_NONE when the key was freed.
static func translate(k: Key) -> Key:
	if _to_standard.has(k):
		return _to_standard[k]
	if _freed.has(k):
		return KEY_NONE
	return k


static func has_custom() -> bool:
	return not custom.is_empty()


## Binds [param action] to [param k]. If another action had [param k], the
## two swap keys. Returns false for a fixed key.
static func bind(action: StringName, k: Key) -> bool:
	if is_fixed(k) or k == KEY_NONE:
		return false
	var old := key_for(action)
	for a in ACTIONS:
		if a[0] != action and key_for(a[0]) == k:
			_assign(a[0], old)
	_assign(action, k)
	_rebuild()
	return true


static func reset(action: StringName) -> void:
	# Whoever holds this action's standard key gets their own key back first.
	var std := standard_key(action)
	for a in ACTIONS:
		if a[0] != action and key_for(a[0]) == std:
			bind(a[0], key_for(action))
	custom.erase(action)
	_rebuild()


static func reset_all() -> void:
	custom.clear()
	_rebuild()


static func _assign(action: StringName, k: Key) -> void:
	if k == standard_key(action):
		custom.erase(action)
	else:
		custom[action] = k


static func _rebuild() -> void:
	_to_standard.clear()
	_freed.clear()
	var bound := {}
	for a in ACTIONS:
		bound[key_for(a[0])] = true
	for a in ACTIONS:
		var k := key_for(a[0])
		if k != a[2]:
			_to_standard[k] = a[2]
			if not bound.has(a[2]):
				_freed[a[2]] = true


static func load_from(cfg: ConfigFile) -> void:
	custom.clear()
	if cfg.has_section("keys"):
		for a in ACTIONS:
			var k := int(cfg.get_value("keys", String(a[0]), a[2]))
			if k != a[2] and not is_fixed(k):
				custom[a[0]] = k
	_rebuild()


static func save_to(cfg: ConfigFile) -> void:
	for a in ACTIONS:
		if custom.has(a[0]):
			cfg.set_value("keys", String(a[0]), int(custom[a[0]]))
