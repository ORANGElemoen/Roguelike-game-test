class_name RunSave
extends RefCounted
## One saved expedition, so Load save on the main menu picks a run back up
## where it was left on the mountain map. Each profile has
## SaveProfiles.RUN_SLOTS slots; this reads and writes the active one
## (SaveProfiles.active_slot) unless a slot is named.
##
## Saved: the seed (the map, encounters and rewards all come from it), where
## the climber is and has been, every plain field of ExpeditionState (Grip,
## Stamina, score, sections, status, and any number or text field added
## later), the deck (card ids and Supplies), each trader's stock (what was
## bought) and the run's stats. The game saves after every stop on the map, never in the
## middle of a climb: loading puts you back on the map where you were.
## A finished run (summit or fall) deletes the save, as in most roguelikes.

## "" = the active profile's active slot (SaveProfiles.run_path()).
const PATH := ""
## Where the one run was kept before profiles (moved into Profile 1 once).
const LEGACY_PATH := "user://run_save.json"
const VERSION := 1
## Fields written by hand or rebuilt from the seed.
const SKIP := ["config", "map", "deck", "base_config"]

## Where to save; tests point this somewhere else ("" = the active slot).
static var path: String = PATH


## The file of run slot [param slot] (0 = the active slot) of the active profile.
static func file(slot: int = 0) -> String:
	if path != "":
		return path
	return SaveProfiles.run_path(slot)


static func exists(slot: int = 0) -> bool:
	return FileAccess.file_exists(file(slot))


static func delete(slot: int = 0) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file(slot)))


## Renames the run saved in [param slot] ("" = back to "Run N") without
## loading it. Returns true on success.
static func rename(slot: int, new_name: String) -> bool:
	if not exists(slot):
		return false
	var f := FileAccess.open(file(slot), FileAccess.READ)
	if f == null:
		return false
	var json := JSON.new()
	var ok := json.parse(f.get_as_text()) == OK
	f.close()
	if not ok or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	var fields: Dictionary = data.get("fields", {})
	fields["run_name"] = ProfileLook.clean_name(new_name)
	data["fields"] = fields
	var w := FileAccess.open(file(slot), FileAccess.WRITE)
	if w == null:
		return false
	w.store_string(JSON.stringify(data, "\t"))
	w.close()
	return true


## Writes the expedition and its stats. Returns true on success.
static func save(expedition: ExpeditionState, stats: RunStats) -> bool:
	if expedition == null:
		return false
	var data := to_dict(expedition, stats)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(file().get_base_dir()))
	var f := FileAccess.open(file(), FileAccess.WRITE)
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
		"saved_unix": Time.get_unix_time_from_system(),
		"seed": expedition.seed,
		"fields": fields,
		"deck": expedition.deck.to_dict() if expedition.deck != null else {},
		"traders": _traders_to_dict(expedition),
		"stats": stats.to_dict() if stats != null else {},
	}


## Reads the save in [param slot] (0 = the active slot): {"expedition":
## ExpeditionState, "stats": RunStats, "saved_at": String}, or {} if there
## is none or it can't be read.
static func load_run(config: ExpeditionConfig, pool: CardPool = null, slot: int = 0) -> Dictionary:
	if not exists(slot):
		return {}
	var f := FileAccess.open(file(slot), FileAccess.READ)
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
	var fields: Dictionary = data.get("fields", {})
	# The grade's rules shape the mountain, so they go on before it's made.
	var grade := DifficultyGrades.clamp_grade(int(fields.get("grade", 0)))
	var run_config := DifficultyGrades.apply(config, grade)
	# A Daily Climb or a challenge route (Stage 9) brings its own rules.
	var special := StringName(fields.get("special", ""))
	if special != &"":
		run_config = SpecialRuns.config_for(config, special, String(fields.get("daily_date", "")))
	var e := ExpeditionState.create(run_config, int(data.seed), deck)
	e.base_config = config
	for p in e.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or SKIP.has(p.name) or not fields.has(p.name):
			continue
		_restore(e, p.name, fields[p.name])
	_traders_from_dict(e, data.get("traders", {}), pool)
	if e.current_id >= 0 and e.map.node(e.current_id) == null:
		return {}  # the map no longer matches this save
	return {
		"expedition": e,
		"stats": RunStats.from_dict(data.get("stats", {})),
		"saved_at": String(data.get("saved_at", "")),
	}


## "22 Dec, 18:40" from a save's saved_at ("" if there is none).
static func saved_when(saved_at: String) -> String:
	var d := Time.get_datetime_dict_from_datetime_string(saved_at, false)
	if saved_at == "" or not d.has("month"):
		return ""
	const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s, %02d:%02d" % [int(d.day), MONTHS[clampi(int(d.month) - 1, 0, 11)], int(d.hour), int(d.minute)]


## A short line for the menu: "Act II · Section 3 of 7 · score 2,140".
static func describe(e: ExpeditionState) -> String:
	var cur := e.current()
	var where := "Base camp" if cur == null else "%s · %s" % [e.act_label(cur.act), e.section_label(cur)]
	var line := "%s · Grip %d · score %s" % [where, e.grip, UIStyle.thousands(e.score)]
	if e.pitch_mode:
		line = "%s · Grip %d · %s m climbed" % [where, e.grip, UIStyle.thousands(e.score)]
	var special := SpecialRuns.label(e)
	if special != "":
		return special + " · " + line
	return ("Grade %d · " % e.grade) + line if e.grade > 0 else line


## Traders already visited: the cards on offer, what was bought, the sale
## and the meal, so a loaded run can't buy the same card twice.
static func _traders_to_dict(e: ExpeditionState) -> Dictionary:
	var out := {}
	var traders: Variant = e.get("_traders")
	if not traders is Dictionary:
		return out
	for id in traders:
		var t: TraderStock = traders[id]
		out[str(id)] = {
			"cards": t.cards.map(func(c: CardDefinition) -> String: return String(c.id)),
			"sold": Array(t.sold),
			"sale_index": t.sale_index,
			"sale_percent": t.sale_percent,
			"meal_eaten": t.meal_eaten,
		}
	return out


static func _traders_from_dict(e: ExpeditionState, data: Dictionary, pool: CardPool) -> void:
	var traders: Variant = e.get("_traders")
	if not traders is Dictionary:
		return
	for key in data:
		var d: Dictionary = data[key]
		var t := TraderStock.new()
		var ids: Array = d.get("cards", [])
		var sold: Array = d.get("sold", [])
		for i in ids.size():
			var c := pool.get_card(StringName(ids[i]))
			if c == null:
				continue
			t.cards.append(c)
			t.sold.append(bool(sold[i]) if i < sold.size() else false)
		t.sale_index = int(d.get("sale_index", -1))
		t.sale_percent = int(d.get("sale_percent", 0))
		t.meal_eaten = bool(d.get("meal_eaten", false))
		traders[int(key)] = t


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
