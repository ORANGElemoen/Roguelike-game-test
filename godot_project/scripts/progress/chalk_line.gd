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


## How many steps a lifetime total of [param total] has reached.
static func reached(total: int) -> int:
	var n := 0
	for s in STEPS:
		if total >= int(s.at):
			n += 1
	return n


## The next step above [param total], or {} once the line is done.
static func next_step(total: int) -> Dictionary:
	for s in STEPS:
		if total < int(s.at):
			return s
	return {}


## The steps passed going from [param before] to [param after], in order.
static func passed(before: int, after: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in STEPS:
		if before < int(s.at) and after >= int(s.at):
			out.append(s)
	return out


## Where [param total] sits between the last step and the next:
## [from, to] (both lifetime totals; from = 0 before the first step).
## After the last step: [last, last].
static func segment(total: int) -> Array:
	var from := 0
	for s in STEPS:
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
	for i in STEPS.size():
		if String(STEPS[i].kind) == kind and String(STEPS[i].id) == String(id):
			return i
	return -1


## The card ids the chalk line holds back.
static func cards() -> Array[StringName]:
	var out: Array[StringName] = []
	for s in STEPS:
		if String(s.kind) == "card":
			out.append(StringName(s.id))
	return out


## The card ids still held back at lifetime total [param total].
static func locked_cards(total: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for s in STEPS:
		if String(s.kind) == "card" and total < int(s.at):
			out.append(StringName(s.id))
	return out


## The lifetime total a picture opens at (0 = open from the start).
static func picture_at(picture_id: String) -> int:
	var i := step_index("picture", picture_id)
	return int(STEPS[i].at) if i >= 0 else 0


## The lifetime total a tally board line opens at (-1 = not a chalk line).
static func board_at(line_id: StringName) -> int:
	var i := step_index("board", line_id)
	return int(STEPS[i].at) if i >= 0 else -1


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
	return "Next: %s at %s" % [reward_text(s), UIStyle.thousands(int(s.at))]
