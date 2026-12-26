class_name TallyBoard
extends RefCounted
## Achievements (v0.2), as lines on the Sent-Down Inn's tally board: the
## chalkboard above the bar where every climber has a line (LORE.md, "The
## tally board"). The mountain chalks a new line beside Jeff's name when he
## does something worth remembering: "Sent down 100 times", "Signed the
## register as Gerald".
##
## Each line is earned from the profile's own totals, so profiles from
## before v0.2 get theirs the next time they're loaded. New lines are
## chalked on in the morning's tally beat before the next run
## (RunOpening) and listed on Progress → The tally board (TallyBoardPanel).

## [id, the board's line, a word under it once earned, the hint before].
const LINES: Array = [
	[&"sent_down_1", "Sent down for the first time", "Morning, Mags.", "Fall off Old Tally once."],
	[&"sent_down_10", "Sent down 10 times", "Mags leaves a cushion out now.", "Wake on the inn's doorstep ten times."],
	[&"sent_down_100", "Sent down 100 times", "The doorstep knows your name.", "Wake on the inn's doorstep a hundred times."],
	[&"sent_down_212", "Sent down 212 times", "Level with Mags. She's buying.", "Match Mags's record."],
	[&"register_1", "Signed the register", "J. Morrow (the other one).", "Reach the summit."],
	[&"register_10", "Signed the register 10 times", "The tin knows your handwriting.", "Reach the summit ten times."],
	[&"register_gerald", "Signed the register as Gerald", "He still wants his biscuits back.", "Gerald has never signed the register. Yet."],
	[&"grade_8", "Signed it at Grade 8, heavy packs", "The way June climbed in 1990.", "Reach the summit at Grade 8."],
	[&"all_pages", "Read every one of June's pages", "Write your own.", "Bring all nine of June's pages down."],
	[&"sections_100", "Climbed 100 sections", "That's a lot of chalk, Kevin.", "Climb a hundred sections, over any number of runs."],
	[&"score_50k", "Scored 50,000 in one run", "The mountain wrote it bigger.", "Score 50,000 points in one run."],
	[&"runs_50", "Finished 50 runs", "A regular.", "Finish fifty runs, summit or not."],
	[&"traders_25", "Visited Prue and Biscuit 25 times", "On the loyalty scheme for life.", "Stop at a trader twenty-five times."],
	[&"plus_10", "Finished 10 runs with a + card", "Crimps like June.", "Finish ten runs with an upgraded card in your deck."],
	# Stage 7: three lines on the chalk line (ChalkLine), one for the guidebook.
	[&"chalk_100k", "100,000 on the chalk line", "Mags had to start a second board.", "Put 100,000 points on the chalk line, over any number of runs."],
	[&"chalk_500k", "Half a million on the chalk line", "Prue sells Mags chalk by the sack now.", "Put 500,000 points on the chalk line."],
	[&"chalk_1m", "A million on the chalk line", "The whole line's yours, love. Mags.", "Put a million points on the chalk line."],
	[&"guidebook_all", "Ticked all of Mags's guidebook", "She's writing a second one. For you.", "Tick every goal in Mags's guidebook."],
]


## v0.3's words for the lines whose v0.2 words speak of sections and
## points: [line, hint]. The rest read the same in both.
const PITCH_WORDS := {
	&"sections_100": ["Topped 100 pitches", "Top a hundred pitches, over any number of runs."],
	&"score_50k": ["Climbed 4,000 m in one run", "Climb 4,000 m in one run (above the summit counts)."],
	&"chalk_100k": ["8,000 m on the chalk line", "Put 8,000 m on the chalk line, over any number of runs."],
	&"chalk_500k": ["40,000 m on the chalk line", "Put 40,000 m on the chalk line."],
	&"chalk_1m": ["80,000 m on the chalk line", "Put 80,000 m on the chalk line."],
	&"traders_25": ["Visited Prue and Biscuit 25 times", "Stop at Prue's stall twenty-five times."],
}
## Metres in one v0.3 run for the score_50k line.
const PITCH_BIG_RUN := 4000


## Whether [param p] has done what line [param id] asks.
static func met(id: StringName, p: PlayerProfile) -> bool:
	match id:
		&"sent_down_1":
			return p.falls >= 1
		&"sent_down_10":
			return p.falls >= 10
		&"sent_down_100":
			return p.falls >= 100
		&"sent_down_212":
			return p.falls >= 212
		&"register_1":
			return p.summits >= 1
		&"register_10":
			return p.summits >= 10
		&"register_gerald":
			return p.gerald_summits >= 1
		&"grade_8":
			return p.best_summit_grade >= DifficultyGrades.MAX
		&"all_pages":
			return p.pages_read.size() >= LoreText.PAGES.size()
		&"sections_100":
			return p.sections_climbed >= 100
		&"score_50k":
			return p.best_score >= 50000 or p.pitch_best_metres >= PITCH_BIG_RUN
		&"runs_50":
			return p.runs_finished >= 50
		&"traders_25":
			return p.traders_visited >= 25
		&"plus_10":
			return p.upgraded_runs >= 10
		&"chalk_100k", &"chalk_500k", &"chalk_1m":
			return ChalkLine.opened(p, "board", id)
		&"guidebook_all":
			return Guidebook.all_done(p)
	return false


## Line [param id] as [id, line, word under it, hint], in the words of the
## game being played.
static func line(id: StringName) -> Array:
	for l in LINES:
		if l[0] == id:
			if ExpeditionGame.use_pitch and PITCH_WORDS.has(id):
				return [l[0], PITCH_WORDS[id][0], l[2], PITCH_WORDS[id][1]]
			return l
	return []


static func text(id: StringName) -> String:
	var l := line(id)
	return l[1] if not l.is_empty() else String(id)


## True when a profile signing the register under [param name] signs it
## as Gerald.
static func is_gerald(name: String) -> bool:
	return name.strip_edges().to_lower().begins_with("gerald")


## Chalks up every line [param p] has now earned and not yet got: adds them
## to p.board and p.board_new (for the next morning). Returns the new ids.
static func update(p: PlayerProfile) -> Array[String]:
	var fresh: Array[String] = []
	for l in LINES:
		var id := String(l[0])
		if not p.board.has(id) and met(l[0], p):
			p.board.append(id)
			p.board_new.append(id)
			fresh.append(id)
	return fresh
