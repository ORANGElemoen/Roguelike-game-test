class_name VoiceLines
extends RefCounted
## Every spoken line in the game (polish item 9, 23 Dec 2026), built from the
## text in LoreText so the words on screen and the recording script never
## drift apart. Each line has an id that is also its file name:
##
##   res://assets/audio/voice/<speaker>/<id>.ogg   (or .wav or .mp3)
##
## documentation/VOICE_SCRIPT.md and assets/audio/voice/lines.csv are
## written from this list by scripts/tools/write_voice_script.gd (a test
## checks they match). VoiceDirector plays the lines.

const ROOT := "res://assets/audio/voice/"
const SPEAKERS: Array[String] = ["jeff", "june", "lily", "mags", "prue", "dez", "hennie", "kasia", "narrator"]
## One line on each voice, for whoever records it.
const DIRECTIONS := {
	"jeff": "Jeff Morrow, 36, a rates-office clerk on his first mountain. Polite to a fault, nervous, funny; apologises to rocks. Talks to Kevin, his chalk bag.",
	"june": "Nana June Morrow. Her pages are her own words as she wrote them, from 1966 (young, cocky) to 1990 (older, steady, saying goodbye). Her replies are June at 92: sharp, funny, warm.",
	"lily": "Lily Morrow, Jeff's mum, in her fifties; grew up in Tallyford, now runs a dive shop in Perth. Quiet and moved, on the phone.",
	"mags": "Mags, landlady of the Sent-Down Inn. Dry, warm, unflappable; tea solves everything. Sent down 212 times herself.",
	"prue": "Prue Aldana, travelling trader with Biscuit the mule. Brisk, cheerful haggler. The sale is always \"a mistake\".",
	"dez": "Dez (they/them), a very good climber who keeps getting stranded helping others. Upbeat and kind.",
	"hennie": "Hennie, keeper of the stone hut under the Icefall. Slow, gruff, kind; quotes Arthur.",
	"kasia": "Kasia, leader of the sponsored Apex expedition. Confident, camera-ready, competitive but friendly.",
	"narrator": "The storyteller between scenes. Warm and unhurried, like reading aloud by a fire. Optional: the game shows the words either way.",
}

## Lines whose quotes belong to more than one person, split into takes by
## speaker so nobody says another character's words (full playtest, 23 Dec
## 2026). Key: the line's id; value: [id, speaker, text] per take, in order.
const SPLITS := {
	"june_reply_3": [["lily_reply_3", "lily", "She never told me she climbed it with me in mind."]],
	"june_reply_8": [
		["june_reply_8", "june", "Did you sign it? What did you write?"],
		["jeff_reply_8", "jeff", "Mostly 'here to fetch her'."],
		["june_reply_8_end", "june", "Go back and write a proper page."],
	],
	"mags_fall_act2_01": [
		["mags_fall_act2_01", "mags", "Seracs?"],
		["jeff_fall_act2_01", "jeff", "Seracs."],
	],
}

static var _all: Array = []
## Line id -> the take ids it was split into (SPLITS), in order.
static var _takes: Dictionary = {}
static var _by_text: Dictionary = {}
static var _by_id: Dictionary = {}


## Every line: {id, speaker, text (what to say), shown (as on screen), when}.
static func all() -> Array:
	if _all.is_empty():
		_build()
	return _all


static func line(id: String) -> Dictionary:
	all()
	return _by_id.get(id, {})


## Ids whose on-screen text is [param shown] (Jeff's bubble, end screens).
static func ids_for_text(shown: String) -> Array:
	all()
	return _by_text.get(shown, [])


## res://.../voice/<speaker>/<id> without an extension.
static func base_path(id: String) -> String:
	var l := line(id)
	return ROOT + String(l.get("speaker", "narrator")) + "/" + id


static func _add(id: String, speaker: String, text: String, shown: String, when: String) -> void:
	if SPLITS.has(id):
		_takes[id] = []
		for part in SPLITS[id]:
			_takes[id].append(part[0])
			_add_one(part[0], part[1], part[2], shown, when)
		return
	_takes[id] = [id]
	_add_one(id, speaker, text, shown, when)


## The take ids for line [param id] in order ([id] unless it is split).
static func takes(id: String) -> Array:
	all()
	return _takes.get(id, [])


static func _add_one(id: String, speaker: String, text: String, shown: String, when: String) -> void:
	var l := {"id": id, "speaker": speaker, "text": text, "shown": shown, "when": when}
	_all.append(l)
	_by_id[id] = l
	if shown != "":
		if not _by_text.has(shown):
			_by_text[shown] = []
		_by_text[shown].append(id)


## The words inside "quotes" in [param s], joined.
static func quoted(s: String) -> String:
	var re := RegEx.new()
	re.compile("\"([^\"]*)\"")
	var parts: PackedStringArray = []
	for m in re.search_all(s):
		parts.append(_sentence(m.get_string(1)))
	return " ".join(parts)


## One quoted piece as a spoken sentence: a trailing comma (\"A slip's not
## a fall,\" Nana says) becomes a full stop, and a piece with no end mark
## gets one, so the parts don't run together when read aloud.
static func _sentence(part: String) -> String:
	var t := part.strip_edges()
	while t.ends_with(",") or t.ends_with(";") or t.ends_with(":"):
		t = t.substr(0, t.length() - 1).strip_edges()
	if t != "" and not (t.ends_with(".") or t.ends_with("!") or t.ends_with("?") or t.ends_with("…")):
		t += "."
	return t


static func _n(i: int) -> String:
	return "%02d" % (i + 1)


static func _build() -> void:
	_all = []
	_by_text = {}
	_by_id = {}
	_takes = {}
	# Jeff on the mountain.
	for moment in LoreText.JEFF_LINES:
		var lines: Array = LoreText.JEFF_LINES[moment]
		for i in lines.size():
			_add("jeff_%s_%s" % [moment, _n(i)], "jeff", lines[i], lines[i], "Over Jeff while climbing (%s)" % moment)
	for i in LoreText.JEFF_CRUX_LINES.size():
		var l: String = LoreText.JEFF_CRUX_LINES[i]
		_add("jeff_crux_act%d" % (i + 1), "jeff", l, l, "Before Act %d's major challenge" % (i + 1))
	_add("jeff_morning_mags", "jeff", "Morning, Mags.", "", "Waking on the inn's doorstep after a fall, after the narration")
	for g in LoreText.PAGES.size():
		if jeff_starts_page(g):
			var first := String(LoreText.PAGES[g]).split("\n")[0]
			_add("jeff_reads_page_%d" % g, "jeff", first, "", "Summit: Jeff reads the opening line of June's page before her voice takes over")
	# Nana June.
	for g in LoreText.PAGES.size():
		var t: String = LoreText.PAGES[g]
		_add("june_page_%d_%d" % [g, LoreText.PAGE_YEARS[g]], "june", t.replace("\n\n", " "), "", "Her register page for grade %d, %d" % [g, LoreText.PAGE_YEARS[g]])
	for g in LoreText.JUNE_REPLIES.size():
		var r: String = LoreText.JUNE_REPLIES[g]
		var q := quoted(r)
		if q != "":
			_add("june_reply_%d" % g, "june", q, "", "Juniper House, after Jeff reads her grade %d page" % g)
	# Mags.
	for a in LoreText.MAGS_FALL_LINES.size():
		var lines: Array = LoreText.MAGS_FALL_LINES[a]
		for i in lines.size():
			_add("mags_fall_act%d_%s" % [a + 1, _n(i)], "mags", quoted(lines[i]), lines[i], "End screen after a fall in Act %d" % (a + 1))
	# Mags's first-time tips (MagsTips).
	# v0.3 adds four of its own (PITCH_ORDER shares "trader" with ORDER).
	var tips: Array = MagsTips.ORDER.duplicate()
	for moment in MagsTips.PITCH_ORDER:
		if not tips.has(moment):
			tips.append(moment)
	for moment in tips:
		_add(MagsTips.voice_id(moment), "mags", MagsTips.line(moment), "", String(MagsTips.WHEN[moment]))
	# Prue.
	for moment in LoreText.PRUE_LINES:
		var lines: Array = LoreText.PRUE_LINES[moment]
		for i in lines.size():
			_add("prue_%s_%s" % [moment, _n(i)], "prue", lines[i], lines[i], "At her stall (%s)" % moment)
	# Event characters.
	for who in LoreText.EVENT_GREETINGS:
		var lines: Array = LoreText.EVENT_GREETINGS[who]
		for i in lines.size():
			_add("%s_greet_%s" % [who, _n(i)], String(who), quoted(lines[i]), lines[i], "Greeting at their event")
	# Lines said at one particular event (v0.2's new events).
	for ev in LoreText.EVENT_LINES:
		var who := String(LoreText.EVENT_LINES[ev][0])
		var shown := String(LoreText.EVENT_LINES[ev][1])
		var title := MapEventLibrary.get_event(ev).title if MapEventLibrary.get_event(ev) != null else String(ev)
		_add("%s_event_%s" % [who, ev], who, quoted(shown), shown, "At the event: %s" % title)
	# The morning at the inn (RunOpening): Mags, and Jeff's answer after a page.
	for l in LoreText.morning_lines():
		_add(String(l.id), String(l.speaker), String(l.text), "", String(l.when))
	# The narrator (optional).
	for i in LoreText.OPENING.size():
		_add("narr_opening_%d" % (i + 1), "narrator", LoreText.OPENING[i].text, "", "The opening, panel %d" % (i + 1))
	_add("narr_sent_down", "narrator", String(LoreText.SENT_DOWN.text).replace(" Jeff: \"Morning, Mags.\"", ""), "", "After a fall, before Jeff's \"Morning, Mags.\"")
	_add("narr_register_first", "narrator", LoreText.REGISTER_FIRST, "", "The first summit, at the register")
	_add("narr_register_again", "narrator", LoreText.REGISTER_AGAIN, "", "Later summits, at the register")
	_add("narr_register_no_page", "narrator", LoreText.REGISTER_NO_PAGE, "", "A summit with no new page")
	_add("narr_reading", "narrator", LoreText.READING, "", "Juniper House, before the reading")
	_add("narr_ending", "narrator", LoreText.ENDING.replace("\n\n", " "), "", "After the last page (Grade 8): Jeff goes to write his own page")


## True when June's page for [param grade] opens with a line of its own
## (grades 0 and 8), so Jeff can read that line at the summit before her
## voice reads the page. A one-paragraph page has no such line: Jeff would
## read the whole page and June would read it again straight after, so
## June reads it alone.
static func jeff_starts_page(grade: int) -> bool:
	return String(LoreText.PAGES[clampi(grade, 0, LoreText.PAGES.size() - 1)]).contains("\n\n")


## What to say for a story panel, in order (VoiceDirector).
## [param count] is how many panels the scene has: a page on its own is
## June reading from her book; in the summit scene Jeff reads its opening
## line first when it has one (jeff_starts_page).
static func ids_for_panel(panel: Dictionary, count: int) -> Array:
	# A panel that names its own lines (the morning at the inn) says those.
	if panel.has("voices"):
		return (panel.voices as Array).duplicate()
	var art := String(panel.get("art", ""))
	var text := String(panel.get("text", ""))
	if String(panel.get("kind", "")) == "page":
		var parts := art.split("_")  # june_page_<g>_<year>
		var g := int(parts[2]) if parts.size() >= 4 else 0
		return (["jeff_reads_page_%d" % g] if count > 1 and jeff_starts_page(g) else []) + [art]
	if art.begins_with("opening_"):
		return ["narr_opening_%s" % art.split("_")[1]]
	match art:
		"sent_down_doorstep":
			return ["narr_sent_down", "jeff_morning_mags"]
		"juniper_house_reading":
			return ["narr_reading"]
		"ending_jeff_page":
			return ["narr_ending"]
		"summit_register_reading":
			if text == LoreText.REGISTER_FIRST:
				return ["narr_register_first"]
			if text == LoreText.REGISTER_AGAIN:
				return ["narr_register_again"]
			return ["narr_register_no_page"]
		"juniper_house_reply":
			var g := LoreText.JUNE_REPLIES.find(text)
			return takes("june_reply_%d" % g) if g >= 0 else []
	return []


static func _by_id_has(id: String) -> bool:
	all()
	return _by_id.has(id)
