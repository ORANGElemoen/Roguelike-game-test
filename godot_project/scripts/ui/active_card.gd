class_name ActiveCard
extends CardView
## An active card in the decision-window hand: full-size illustrated card
## with its cost gem, effect, play windows, keyboard shortcut and whether
## it can be afforded right now. All drawing and interaction lives in
## CardView, which the passive row reuses at compact size.


func setup_active(p_card: CardDefinition, p_index: int, p_key: String) -> void:
	setup(p_card, CardView.Layout.FULL, p_index, p_key)
