class_name InkWriter
extends RefCounted
## June's handwriting on a register page, written in line by line: the pen
## runs along one ruled line, pauses, then starts the next. Each letter
## goes down as wet, darker ink and dries to the page's brown over
## DRY_TIME. StoryScene lays the page out and calls [method draw] with the
## seconds since the writing began; [method total_time] says when the last
## letter is down.

## Letters a second while the pen moves along a line.
const CPS := 45.0
## Pause between one line and the next (a blank line counts as a short one).
const LINE_PAUSE := 0.22
const BLANK_PAUSE := 0.12
## How long a fresh letter takes to fade in from the nib, and to dry.
const NIB_TIME := 0.12
const DRY_TIME := 1.1

var font: Font
var font_size: int = 22
## The wrapped lines, and for each the x offset of every letter.
var lines: PackedStringArray = PackedStringArray()
var _offsets: Array = []
## When each line starts, in seconds from the beginning.
var _starts: PackedFloat32Array = PackedFloat32Array()
var _total: float = 0.0


func _init(p_font: Font = null, p_size: int = 22) -> void:
	font = p_font if p_font != null else UIStyle.hand_font()
	font_size = p_size


## Wraps [param text] to [param width] (keeps blank lines between
## paragraphs) and works out the timing.
func set_text(text: String, width: float) -> void:
	lines = wrap_lines(text, font, font_size, width)
	_offsets.clear()
	_starts.clear()
	var t := 0.0
	for line in lines:
		_starts.append(t)
		var offs := PackedFloat32Array()
		for j in line.length():
			offs.append(font.get_string_size(line.substr(0, j), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		_offsets.append(offs)
		t += line.length() / CPS + (LINE_PAUSE if line.strip_edges() != "" else BLANK_PAUSE)
	_total = maxf(0.0, t - LINE_PAUSE)


## Seconds until the last letter is down.
func total_time() -> float:
	return _total


## Lines of [param text] no wider than [param width]: words wrap greedily,
## a "\n" starts a new line and a blank line stays blank.
static func wrap_lines(text: String, f: Font, fs: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	for para in text.split("\n"):
		if para.strip_edges() == "":
			out.append("")
			continue
		var line := ""
		for word in para.split(" ", false):
			var trial := word if line == "" else line + " " + word
			if line != "" and f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				out.append(line)
				line = word
			else:
				line = trial
		out.append(line)
	return out


## How many lines have started by [param t] (0 to lines.size()).
func lines_started(t: float) -> int:
	var n := 0
	for s in _starts:
		if t >= s:
			n += 1
	return n


## Draws the page's writing as it stands [param t] seconds in. Line i's
## baseline is at [param origin] + i * [param line_h] down.
func draw(ci: CanvasItem, origin: Vector2, line_h: float, t: float, ink: Color, wet: Color) -> void:
	for i in lines.size():
		var line: String = lines[i]
		if line == "":
			continue
		var s: float = _starts[i]
		if t < s:
			break
		var base := origin + Vector2(0, i * line_h)
		var offs: PackedFloat32Array = _offsets[i]
		var written := (t - s) * CPS
		# Letter by letter even once dry, so nothing shifts when the ink settles.
		for j in mini(line.length(), ceili(written)):
			var age := t - (s + j / CPS)
			var c := wet.lerp(ink, clampf(age / DRY_TIME, 0.0, 1.0))
			c.a *= clampf(age / NIB_TIME, 0.0, 1.0)
			ci.draw_char(font, base + Vector2(offs[j], 0), line[j], font_size, c)
