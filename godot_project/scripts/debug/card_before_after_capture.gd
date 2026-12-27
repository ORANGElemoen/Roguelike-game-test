extends SceneTree
## A card before and after a change, side by side, for reports. The old
## card's numbers are passed on the command line, so any card can be shown:
##
##   godot --path . --resolution 1280x720 --script res://scripts/debug/card_before_after_capture.gd -- \
##       --card=train --old-title="Train" --old-cost=2 --old-fx='{"pace_per_turn": 3}' \
##       --old-text="Every turn this pitch: Pace +{pace_per_turn}." --out=FILE.png

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2, s.find("=") - 2)] = s.substr(s.find("=") + 1)
	var id := StringName(a.get("card", "train"))
	var row: Dictionary = PitchCardLibrary.rows()[id]
	var new_card := PitchCardLibrary.make(id)
	var saved := row.duplicate(true)
	row.title = a.get("old-title", row.title)
	row.cost = int(a.get("old-cost", row.cost))
	if a.has("old-fx"):
		row.fx = JSON.parse_string(a["old-fx"])
	row.text = a.get("old-text", row.text)
	var old_card := PitchCardLibrary.make(id)
	for k in saved:
		row[k] = saved[k]
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.11, 0.11)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var labels := ["BEFORE", "AFTER"]
	var cards := [old_card, new_card]
	for i in 2:
		var v := PitchCardView.new().setup(cards[i], "")
		v.scale = Vector2(1.6, 1.6)
		v.position = Vector2(330 + i * 380, 170)
		v.home = v.position
		root.add_child(v)
		var l := Label.new()
		l.text = labels[i]
		l.add_theme_font_override("font", UIStyle.display_font(900))
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_color", UIStyle.GOLD if i == 1 else UIStyle.CREAM_DIM)
		l.position = Vector2(330 + i * 380 + 70, 110)
		root.add_child(l)
	for k in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a.get("out", "user://card_before_after.png"))
	quit()
