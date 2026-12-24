class_name PitchPanel
extends Control
## A plain Control that draws itself with a callable (the climbing screen's
## panels are small enough that one script draws them all).

var painter: Callable


static func make(parent: Node, rect: Rect2, p_painter: Callable) -> PitchPanel:
	var p := PitchPanel.new()
	p.position = rect.position
	p.size = rect.size
	p.painter = p_painter
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
