class_name MultiplierSteps
extends RefCounted
## Counts the score multiplier's rises within one climb, for a rising note
## (Stage 6, "the big moment", 24 Dec 2026): each time the multiplier on the
## combo plaque goes up, a short note plays a semitone higher than the last.
## The count starts again when the multiplier falls (a slip breaks the
## combo) and when a new climb starts ([method reset]). ComboDisplay owns
## one; AudioDirector plays the note. Presentation only.

## Steps above this hold the top note (an octave up), so a long chain never
## climbs out of the sound's range.
const MAX_STEP := 12

## Rises since the last reset.
var step: int = 0
var _last: float = 1.0


## Starts again from [param multiplier] (a new climb, or a value set
## without animation).
func reset(multiplier: float = 1.0) -> void:
	step = 0
	_last = multiplier


## The multiplier now shows [param multiplier]. Returns the new step (1, 2,
## 3...) when it rose, or 0 when it didn't; a fall resets the count.
func observe(multiplier: float) -> int:
	if multiplier > _last + 0.001:
		_last = multiplier
		step += 1
		return step
	if multiplier < _last - 0.001:
		reset(multiplier)
	return 0


## The note's pitch for [param p_step]: step 1 plays at 1.0, each later step
## a semitone (2^(1/12)) higher, up to an octave.
static func pitch_for(p_step: int) -> float:
	return pow(2.0, float(clampi(p_step, 1, MAX_STEP + 1) - 1) / 12.0)
