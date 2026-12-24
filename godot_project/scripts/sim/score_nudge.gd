class_name ScoreNudge
extends RefCounted
## What one passive card did to a move's score, as a small chip that rises
## off the card in the build row (Stage 6, "the big moment", 24 Dec 2026:
## Balatro's lesson, the player sees which card did what).
##
## CardManager measures each effect as it applies it: the move's points
## before the multiplier ("points") and the score multiplier ("mult"), each
## either added to ("+") or multiplied ("x"). Momentum, Grip and Stamina
## changes are not score and make no chip (the card still flashes).
## Presentation only: the numbers are read, never changed.
##
## A nudge is a Dictionary: {"kind": "points"|"mult", "op": "+"|"x",
## "amount": float, "text": String}.


## The nudges one effect made, from the values before and after it.
static func of_effect(effect: CardEffect, points_before: int, points_after: int, mult_before: float, mult_after: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if points_after != points_before:
		if effect is MultiplyPendingPointsEffect and points_before > 0:
			out.append(make(&"points", "x", (effect as MultiplyPendingPointsEffect).factor))
		else:
			out.append(make(&"points", "+", float(points_after - points_before)))
	if not is_equal_approx(mult_after, mult_before):
		if effect is MultiplyScoreMultiplierEffect:
			out.append(make(&"mult", "x", (effect as MultiplyScoreMultiplierEffect).factor))
		else:
			out.append(make(&"mult", "+", mult_after - mult_before))
	return out


static func make(kind: StringName, op: String, amount: float) -> Dictionary:
	return {"kind": kind, "op": op, "amount": amount, "text": text_for(kind, op, amount)}


## "+30", "x2", "+0.5 mult", "x1.5 mult". Points chips carry no word: the
## row's cards sit right under the score they feed.
static func text_for(kind: StringName, op: String, amount: float) -> String:
	var n := CardEffect.fmt(snappedf(absf(amount), 0.01))
	var t := ("x" + n) if op == "x" else (("+" if amount >= 0.0 else "-") + n)
	return t + " mult" if kind == &"mult" else t


## Every nudge in [param records], in the order the cards fired (strict left
## to right, then follow-ups), each with "card_id", "card_index" and "order"
## (0, 1, 2... over the cards that fired, the position in the HUD's chain).
static func in_order(records: Array[TriggerRecord]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order := 0
	for r in records:
		if r.is_limit_note:
			continue
		for n in r.nudges:
			var d: Dictionary = n.duplicate()
			d["card_id"] = r.card_id
			d["card_index"] = r.card_index
			d["order"] = order
			out.append(d)
		order += 1
	return out
