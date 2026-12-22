class_name KeywordDefinition
extends Resource
## One game term that card tooltips explain (Grip, Momentum, slip...).
##
## To add a keyword, drop a new .tres file using this script into
## res://resources/keywords/ (CardKeywords loads every file there). No code
## changes needed. A card shows the keywords whose [member words] appear in
## its text or type line, in the order they first appear.

@export var id: StringName
## The name shown in bold on the tooltip.
@export var title: String = ""
## Words or phrases to look for, case does not matter; whole words only, and
## a trailing s or es also counts ("hazard" matches "hazards").
@export var words: PackedStringArray = []
## The explanation. May use {max_plays} (cards per pause) and {hand_size}.
@export_multiline var text: String = ""
## The title's colour (match the HUD colour for resources).
@export var color: Color = Color("ecc66e")
## Also shown on every upgraded "+" card, whatever its text says.
@export var on_plus_cards: bool = false
