class_name RunSave
extends RefCounted
## One saved expedition (a single slot), so Load save on the main menu
## picks a run back up where it was left on the mountain map.
##
## Saved: the seed (the map, encounters and rewards all come from it), where
## the climber is and has been, every plain field of ExpeditionState (Grip,
## Stamina, score, sections, status, and any number or text field added
## later, such as a shop currency), the deck (card ids and Supplies) and the
## run's stats. The game saves after every stop on the map, never in the
## middle of a climb: loading puts you back on the map where you were.
## A finished run (summit or fall) deletes the save, as in most roguelikes.

const PATH := "user://run_save.json"
const VERSION := 1
## Fields written by hand or rebuilt from the seed.
const SKIP := ["config", "map", "deck"]

## Where to save; tests point this somewhere else.
static var path: String = PATH


static func exists() -> bool:
	return FileAccess.file_exists(path)


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Writes the expedition and its stats. Returns true on success.
static func save(expedition: ExpeditionState, stats: RunStats) -> bool:
	if expedition == null:
		return false
	var data := to_dict(expedition, stats)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the run: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


static func to_dict(expedition: ExpeditionState, stats: RunStats) -> Dictionary:
	var fields := {}
	for p in expedition.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or SKIP.has(p.name):
			continue
		var v: Variant = expedition.get(p.name)
		if _plain(v):
			fields[p.name] = v
	return {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"seed": expedition.seed,
		"fields": fields,
		"deck": expedition.deck.to_dict() if expedition.deck != null else {},
		"stats": stats.to_dict() if stats != null else {},
	}


## Reads the save: {"expedition": ExpeditionState, "stats": RunStats,
## "saved_at": String}, or {} if there is none or it can't be read.
static func load_run(config: ExpeditionConfig, pool: CardPool = null) -> Dictionary:
	if not exists():
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var json := JSON.new()
	var ok := json.parse(f.get_as_text()) == OK
	f.close()
	if not ok or not json.data is Dictionary:
		return {}
	return from_dict(json.data, config, pool)


static func from_dict(data: Dictionary, config: ExpeditionConfig, pool: CardPool = null) -> Dictionary:
	if int(data.get("version", 0)) != VERSION or not data.has("seed"):
		return {}
	if pool == null:
		pool = CardPool.load_all()
	var deck := PlayerDeck.from_dict(data.get("deck", {}), pool)
	var e := ExpeditionState.create(config, int(data.seed), deck)
	var fields: Dictionary = data.get("fields", {})
	for p in e.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or SKIP.has(p.name) or not fields.has(p.name):
			continue
		_restore(e, p.name, fields[p.name])
	if e.current_id >= 0 and e.map.node(e.current_id) == null:
		return {}  # the map no longer matches this save
	return {
		"expedition": e,
		"stats": RunStats.from_dict(data.get("stats", {})),
		"saved_at": String(data.get("saved_at", "")),
	}


## A short line for the menu: "Act II · Section 3 of 7 · score 2,140".
static func describe(e: ExpeditionState) -> String:
	var cur := e.current()
	var where := "Base camp" if cur == null else "%s · %s" % [e.act_label(cur.act), e.section_label(cur)]
	return "%s · Grip %d · score %s" % [where, e.grip, UIStyle.thousands(e.score)]


static func _plain(v: Variant) -> bool:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_STRING_ARRAY:
			for x in v:
				if not _plain(x):
					return false
			return true
		TYPE_DICTIONARY:
			for k in v:
				if not _plain(v[k]):
					return false
			return true
	return false


## JSON turns every number into a float: cast back to the field's own type.
static func _restore(obj: Object, field: String, saved: Variant) -> void:
	var cur: Variant = obj.get(field)
	match typeof(cur):
		TYPE_INT:
			obj.set(field, int(saved))
		TYPE_FLOAT:
			obj.set(field, float(saved))
		TYPE_BOOL:
			obj.set(field, bool(saved))
		TYPE_STRING:
			obj.set(field, String(saved))
		TYPE_STRING_NAME:
			obj.set(field, StringName(saved))
		TYPE_ARRAY:
			if saved is Array:
				var arr: Array = cur
				var typed_int := arr.get_typed_builtin() == TYPE_INT
				arr.clear()
				for x in saved:
					arr.append(int(x) if typed_int else x)
		TYPE_DICTIONARY:
			if saved is Dictionary:
				var out := {}
				for k in saved:
					var x: Variant = saved[k]
					out[k] = int(x) if typeof(x) == TYPE_FLOAT and float(x) == floorf(float(x)) else x
				obj.set(field, out)
		_:
			if typeof(saved) == typeof(cur):
				obj.set(field, saved)
