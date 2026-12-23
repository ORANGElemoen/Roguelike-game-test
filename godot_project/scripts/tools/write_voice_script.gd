extends SceneTree
## Writes the recording script for every spoken line (VoiceLines):
## documentation/VOICE_SCRIPT.md and godot_project/assets/audio/voice/lines.csv.
## Run after changing any line in LoreText:
##
##   godot --headless --path godot_project --script res://scripts/tools/write_voice_script.gd
##
## tests/unit/test_polish_upgrades.gd checks both files match the game.


func _init() -> void:
	var md_path := ProjectSettings.globalize_path("res://").path_join("../documentation/VOICE_SCRIPT.md")
	var f := FileAccess.open(md_path, FileAccess.WRITE)
	f.store_string(script_markdown())
	f.close()
	var c := FileAccess.open("res://assets/audio/voice/lines.csv", FileAccess.WRITE)
	c.store_string(lines_csv())
	c.close()
	print("wrote %d lines" % VoiceLines.all().size())
	quit(0)


static func lines_csv() -> String:
	var out := "id,speaker,file,when,text\n"
	for l in VoiceLines.all():
		out += "%s,%s,%s,%s,%s\n" % [l.id, l.speaker, "voice/%s/%s.ogg" % [l.speaker, l.id], _csv(l.when), _csv(l.text)]
	return out


static func _csv(s: String) -> String:
	return "\"" + s.replace("\"", "\"\"") + "\""


static func script_markdown() -> String:
	var out := "# Summit Tally voice script\n\n"
	out += "Every line a character says, with the file name the game looks for. Written by `scripts/tools/write_voice_script.gd` from the game's own text (LoreText), so it always matches what's on screen. Don't edit this file by hand: change the line in `scripts/lore/lore_text.gd` and run the tool again.\n\n"
	out += "## How to record and drop lines in\n\n"
	out += "1. Record each line as its own file: mono, 44.1 or 48 kHz, with about 0.2 s of silence at each end. Do a few takes and keep the best.\n"
	out += "2. Make every line about equally loud (normalise them together), so nobody shouts.\n"
	out += "3. Save it under the exact name in the File column, inside `godot_project/assets/audio/voice/`. `.ogg` is best; `.wav` and `.mp3` work too.\n"
	out += "4. Press F5. The game plays your file in place of the placeholder voice. Lines you haven't recorded keep the placeholder (Settings > Spoken lines: With placeholders), or stay silent (Recorded only).\n\n"
	out += "The words are always on screen as well, so a missing file never breaks anything. Total: %d lines.\n" % VoiceLines.all().size()
	for sp in VoiceLines.SPEAKERS:
		var rows := VoiceLines.all().filter(func(l: Dictionary) -> bool: return l.speaker == sp)
		if rows.is_empty():
			continue
		out += "\n## %s (%d lines)\n\n%s\n\n" % [sp.capitalize(), rows.size(), VoiceLines.DIRECTIONS.get(sp, "")]
		out += "| File | When | Line |\n| --- | --- | --- |\n"
		for l in rows:
			out += "| `%s/%s.ogg` | %s | %s |\n" % [l.speaker, l.id, l.when, String(l.text).replace("|", "/").replace("\n", " ")]
	return out
