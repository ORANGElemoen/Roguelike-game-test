class_name ChalkLine
extends RefCounted
## The chalk line (Stage 7, "every run counts", 24 Dec 2026): every
## finished run, a fall as much as a summit, puts its score on the
## profile's lifetime total (PlayerProfile.lifetime_score). Mags chalks it
## along a line on the tally board, and at marks along the line something
## opens: a card, a profile picture or a line on the tally board. So every
## run fills a visible bar toward a real next thing (Slay the Spire's
## score unlocks; Hades' "every run counts").
##
## Honest by design: the bar is the plain points total, filled at the rate
## the runs score. Nothing decays, nothing is timed, and the marks are
## listed with their numbers. The steps come after the nine milestones
## (Unlocks): the first after two or three runs of a new player (about
## 7,000 a run), the last after about 40 runs of a decent one (25,000 a
## run at Grade 0; a skilled player scores 30,000 to 37,000).
##
## Each step: "at" (the lifetime total), "kind" (card, picture or board),
## "id" (the card id, ProfileLook picture id or TallyBoard line id) and
## "name" (what it is, in words).

## PROPOSAL: the marks and what they open. Two of the cards (Bold Line, Big
## Reach) were open from the start before Stage 7; they're uncommon, so a
## new player rarely saw them, and they're neither hazard answers nor build
## cards nor in a kit. The pictures are crops of hazard and card art; the
## board lines are TallyBoard lines that open here.
const STEPS: Array[Dictionary] = [
	{"at": 12000, "kind": "card", "id": &"bold_line", "name": "Bold Line"},
	{"at": 40000, "kind": "picture", "id": "rockfall", "name": "Rockfall"},
	{"at": 70000, "kind": "card", "id": &"big_reach", "name": "Big Reach"},
	{"at": 100000, "kind": "board", "id": &"chalk_100k", "name": "100,000 on the chalk line"},
	{"at": 150000, "kind": "picture", "id": "read_the_rock", "name": "Read the Rock"},
	{"at": 200000, "kind": "picture", "id": "cornice", "name": "The Cornice"},
	{"at": 270000, "kind": "picture", "id": "the_crux", "name": "The Crux"},
	{"at": 350000, "kind": "picture", "id": "spindrift", "name": "Spindrift"},
	{"at": 500000, "kind": "board", "id": &"chalk_500k", "name": "Half a million on the chalk line"},
	{"at": 700000, "kind": "picture", "id": "thin_air", "name": "Thin Air"},
	{"at": 1000000, "kind": "board", "id": &"chalk_1m", "name": "A million on the chalk line"},
]


## v0.3 (the turn-based climb): the same marks, counted in metres climbed
## (PlayerProfile.pitch_lifetime_metres). A v0.3 summit run climbs about
## 1,900 m and a fall in Act II about 700, so the first mark comes after a
## run or two and the last after about 40 good runs. The two card marks
## hold back two v0.3 cards: Big Wall (Long Haul's big move) and Lock Off
## (Iron Grip's Brace doubler), neither in a starting deck.
const PITCH_STEPS: Array[Dictionary] = [
	{"at": 1000, "kind": "card", "id": &"big_wall", "name": "Big Wall"},
	{"at": 3200, "kind": "picture", "id": "rockfall", "name": "Rockfall"},
	{"at": 5600, "kind": "card", "id": &"lock_off", "name": "Lock Off"},
	{"at": 8000, "kind": "board", "id": &"chalk_100k", "name": "8,000 m on the chalk line"},
	{"at": 12000, "kind": "picture", "id": "read_the_rock", "name": "Read the Rock"},
	{"at": 16000, "kind": "picture", "id": "cornice", "name": "The Cornice"},
	{"at": 21600, "kind": "picture", "id": "the_crux", "name": "The Crux"},
	{"at": 28000, "kind": "picture", "id": "spindrift", "name": "Spindrift"},
	{"at": 40000, "kind": "board", "id": &"chalk_500k", "name": "40,000 m on the chalk line"},
	{"at": 56000, "kind": "picture", "id": "thin_air", "name": "Thin Air"},
	{"at": 80000, "kind": "board", "id": &"chalk_1m", "name": "80,000 m on the chalk line"},
]


## The marks for the game being played (v0.3 metres or v0.2 points).
static func steps() -> Array[Dictionary]:
	return PITCH_STEPS if ExpeditionGame.use_pitch else STEPS


## Whether [param profile] has opened the step of [param kind] and
## [param id] on either chalk line (v0.2 points or v0.3 metres), so a
## picture or a board line earned in one game stays open in the other.
static func opened(profile: PlayerProfile, kind: String, id: Variant) -> bool:
	if profile == null:
		return false
	var lines := [[STEPS, profile.lifetime_score], [PITCH_STEPS, profile.pitch_lifetime_metres]]
	var listed := false
	for pair in lines:
		for st in pair[0]:
			if String(st.kind) == kind and String(st.id) == String(id):
				listed = true
				if int(pair[1]) >= int(st.at):
					return true
	return not listed


## A lifetime total as the chalk line counts it: "1,200 m" in v0.3,
## "12,000" in v0.2.
static func amount(total: int) -> String:
	return ("%s m" % UIStyle.thousands(total)) if ExpeditionGame.use_pitch else UIStyle.thousands(total)


## How many steps a lifetime total of [param total] has reached.
static func reached(total: int) -> int:
	var n := 0
	for s in steps():
		if total >= int(s.at):
			n += 1
	return n


## The next step above [param total], or {} once the line is done.
static func next_step(total: int) -> Dictionary:
	for s in steps():
		if total < int(s.at):
			return s
	return {}


## The steps passed going from [param before] to [param after], in order.
static func passed(before: int, after: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in steps():
		if before < int(s.at) and after >= int(s.at):
			out.append(s)
	return out


## Where [param total] sits between the last step and the next:
## [from, to] (both lifetime totals; from = 0 before the first step).
## After the last step: [last, last].
static func segment(total: int) -> Array:
	var from := 0
	for s in steps():
		if total < int(s.at):
			return [from, int(s.at)]
		from = int(s.at)
	return [from, from]


## 0..1 along the current segment.
static func fraction(total: int) -> float:
	var seg := segment(total)
	if int(seg[1]) <= int(seg[0]):
		return 1.0
	return clampf(float(total - int(seg[0])) / float(int(seg[1]) - int(seg[0])), 0.0, 1.0)


static func step_index(kind: String, id: Variant) -> int:
	for i in steps().size():
		if String(steps()[i].kind) == kind and String(steps()[i].id) == String(id):
			return i
	return -1


## The card ids the chalk line holds back.
static func cards() -> Array[StringName]:
	var out: Array[StringName] = []
	for s in steps():
		if String(s.kind) == "card":
			out.append(StringName(s.id))
	return out


## The card ids still held back at lifetime total [param total].
static func locked_cards(total: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for s in steps():
		if String(s.kind) == "card" and total < int(s.at):
			out.append(StringName(s.id))
	return out


## The lifetime total a picture opens at (0 = open from the start).
static func picture_at(picture_id: String) -> int:
	var i := step_index("picture", picture_id)
	return int(steps()[i].at) if i >= 0 else 0


## The lifetime total a tally board line opens at (-1 = not a chalk line).
static func board_at(line_id: StringName) -> int:
	var i := step_index("board", line_id)
	return int(steps()[i].at) if i >= 0 else -1


## What a step opens, in words: "the Bold Line card", "a profile picture:
## Rockfall", "a new line on the tally board".
static func reward_text(s: Dictionary) -> String:
	match String(s.get("kind", "")):
		"card":
			return "the %s card" % String(s.name)
		"picture":
			return "a profile picture: %s" % String(s.name)
		"board":
			return "a new line on the tally board"
	return ""


## The short label under the bar: "Next: the Big Reach card at 70,000".
static func next_text(total: int) -> String:
	var s := next_step(total)
	if s.is_empty():
		return "The whole chalk line is yours. Mags is buying."
	return "Next: %s at %s" % [reward_text(s), amount(int(s.at))]
