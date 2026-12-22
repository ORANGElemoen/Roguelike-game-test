class_name CardKeywords
extends RefCounted
## Finds the game terms a card uses, for the keyword tooltip (CardTips).
## The terms are KeywordDefinition files in [constant DIR]; adding one is
## adding a file.

const DIR := "res://resources/keywords"

static var _all: Array[KeywordDefinition] = []
static var _patterns: Dictionary = {}  # id -> RegEx
static var _loaded: bool = false


## Every keyword, sorted by id so the order never depends on the file system.
static func all() -> Array[KeywordDefinition]:
	_ensure_loaded()
	return _all


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_all.clear()
	_patterns.clear()
	for file in ResourceLoader.list_directory(DIR):
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue
		var kw := load(DIR.path_join(file)) as KeywordDefinition
		if kw == null or kw.words.is_empty():
			continue
		_all.append(kw)
	_all.sort_custom(func(a: KeywordDefinition, b: KeywordDefinition) -> bool: return String(a.id) < String(b.id))
	for kw in _all:
		var alts: PackedStringArray = []
		for w in kw.words:
			alts.append(_escape(w.strip_edges()))
		var re := RegEx.new()
		re.compile("(?i)\\b(?:%s)(?:e?s)?\\b" % "|".join(alts))
		_patterns[kw.id] = re


## The keywords [param card] uses, in the order they first appear in its
## text (its effect, cost and type line).
static func for_card(card: CardDefinition) -> Array[KeywordDefinition]:
	var out: Array[KeywordDefinition] = []
	if card == null:
		return out
	return for_text(search_text(card), card.is_plus)


static func for_text(text: String, plus: bool = false) -> Array[KeywordDefinition]:
	_ensure_loaded()
	var found: Array = []
	for kw in _all:
		var m: RegExMatch = (_patterns[kw.id] as RegEx).search(text)
		if m != null:
			found.append([m.get_start(), kw])
		elif plus and kw.on_plus_cards:
			found.append([text.length(), kw])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and String(a[1].id) < String(b[1].id)))
	var out: Array[KeywordDefinition] = []
	for f in found:
		out.append(f[1])
	return out


## What the tooltip searches: the effect text, then the cost, then the type.
static func search_text(card: CardDefinition) -> String:
	var parts: PackedStringArray = [card.description]
	if card.is_active():
		parts.append(card.cost_text())
		parts.append("active card")
	elif card.is_equipment():
		parts.append("equipment")
	elif card.is_technique():
		parts.append("technique")
	return "  ·  ".join(parts)


## The keyword's text with its numbers filled in.
static func explain(kw: KeywordDefinition) -> String:
	return kw.text.replace("{max_plays}", str(DecisionWindow.MAX_PLAYS)).replace("{hand_size}", str(PlayerDeck.HAND_SIZE))


static func _escape(word: String) -> String:
	var out := ""
	for ch in word:
		if "\\^$.|?*+()[]{}".contains(ch):
			out += "\\" + ch
		elif ch == " ":
			out += "\\s+"
		else:
			out += ch
	return out
