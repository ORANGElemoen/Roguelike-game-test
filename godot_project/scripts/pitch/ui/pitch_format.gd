class_name PitchFormat
extends RefCounted
## Number formats for the v0.3 climb.


## Metres as shown: one decimal under 10, whole metres above, thousands
## separated.
static func metres(v: float) -> String:
	if v < 10.0 and absf(v - roundf(v)) > 0.05:
		return "%.1f" % v
	return UIStyle.thousands(int(round(v)))


static func mult(v: float) -> String:
	if absf(v - roundf(v)) < 0.01:
		return "x%d" % int(round(v))
	return "x%s" % str(snappedf(v, 0.01))
