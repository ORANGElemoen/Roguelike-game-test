class_name CardPool
extends RefCounted
## Every card in the game, loaded from res://resources/cards (sub-folders
## included). Rewards draw from here; the deck editor looks cards up here.
##
## New cards need no code: save a CardDefinition .tres anywhere under
## resources/cards and it joins the pool.

const ROOT := "res://resources/cards"

var cards: Array[CardDefinition] = []
var _by_id: Dictionary = {}


## Loads every card under [param root].
static func load_all(root: String = ROOT) -> CardPool:
	var pool := CardPool.new()
	for path in _card_paths(root):
		var res := load(path)
		if res is CardDefinition:
			pool.add(res)
	pool.cards.sort_custom(func(a: CardDefinition, b: CardDefinition) -> bool:
		if a.category != b.category:
			return a.category < b.category
		return a.display_name < b.display_name)
	return pool


## A pool made from a given list (tests, custom runs).
static func from_cards(list: Array[CardDefinition]) -> CardPool:
	var pool := CardPool.new()
	for card in list:
		pool.add(card)
	return pool


func add(card: CardDefinition) -> void:
	if card == null or _by_id.has(card.id):
		return
	cards.append(card)
	_by_id[card.id] = card


func get_card(id: StringName) -> CardDefinition:
	return _by_id.get(id)


func has(id: StringName) -> bool:
	return _by_id.has(id)


func size() -> int:
	return cards.size()


static func _card_paths(root: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := DirAccess.open(root)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var path := root.path_join(name)
		if dir.current_is_dir():
			if not name.begins_with("."):
				out.append_array(_card_paths(path))
		else:
			# Exported builds list "x.tres.remap"; load() takes the plain path.
			if name.ends_with(".remap"):
				path = path.trim_suffix(".remap")
			if path.ends_with(".tres") or path.ends_with(".res"):
				out.append(path)
		name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out
