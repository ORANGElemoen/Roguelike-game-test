extends SceneTree
## Cards and gear in a row, as the game draws them, for reports:
##
##   godot --path . --resolution 1280x720 --script res://scripts/debug/pitch_cards_capture.gd -- \
##       --cards=tick_marks,crescendo --gear=worry_beads --title="New cards" --out=FILE.png

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2, s.find("=") - 2)] = s.substr(s.find("=") + 1)
	var cards: PackedStringArray = String(a.get("cards", "")).split(",", false)
	var gear: PackedStringArray = String(a.get("gear", "")).split(",", false)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.11, 0.11)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var n := cards.size() + gear.size()
	var scale := 1.25 if n <= 5 else 1.0
	var w := PitchCardView.SIZE.x * scale
	var gap := 24.0
	var x0 := (1280.0 - (n * w + (n - 1) * gap)) * 0.5
	var i := 0
	for id in cards:
		var v := PitchCardView.new().setup(PitchCardLibrary.make(StringName(id)), "")
		v.scale = Vector2(scale, scale)
		v.position = Vector2(x0 + i * (w + gap), 200)
		v.home = v.position
		root.add_child(v)
		i += 1
	for id in gear:
		var tile := PitchPanel.new()
		tile.size = PitchCardView.SIZE
		tile.scale = Vector2(scale, scale)
		tile.position = Vector2(x0 + i * (w + gap), 200)
		var gid := StringName(id)
		tile.painter = func(ci: Control) -> void:
			PitchPickScreen.paint_gear(ci, gid)
		root.add_child(tile)
		i += 1
	var l := Label.new()
	l.text = a.get("title", "")
	l.add_theme_font_override("font", UIStyle.display_font(900))
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", UIStyle.GOLD)
	l.position = Vector2(x0, 120)
	root.add_child(l)
	for k in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a.get("out", "user://new_cards.png"))
	quit()
