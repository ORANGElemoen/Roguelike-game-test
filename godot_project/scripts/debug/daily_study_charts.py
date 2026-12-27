"""Chart for the Daily Climb study (BALANCE_V0_3.md step 19): summit rate
with each twist alone against no twist, for both balance players.

Run: python3 daily_study_charts.py TWIST_RESULTS_DIR OUT.png
"""
import json
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

src, out = sys.argv[1], sys.argv[2]
NAMES = {"prues_day": "Prue's Day", "gift": "A Gift from Mags", "long_light": "Long Light (before: 3 Grip a walk)",
         "long_light_after": "Long Light (now: 1 Grip a walk)", "borrow_alpinist": "Borrowed Rack", "full_pockets": "Full Pockets",
         "hard_rock": "Hard Rock", "warm_camps": "Warm Camps", "cold_snap": "Cold Snap", "curious": "Curious Mountain",
         "borrow_purse": "Prue's Purse", "rich_caches": "Rich Caches"}
BLUE, ORANGE, TEXT, TEXT2, GRID = "#257de0", "#f47230", "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 10.5, "axes.edgecolor": GRID,
                     "xtick.color": TEXT2, "ytick.color": TEXT, "text.color": TEXT, "axes.labelcolor": TEXT2})


def val(t, p):
    return json.load(open(os.path.join(src, "%s_%s.json" % (t, p))))["summit"]


base = {p: val("none", p) for p in ("smart", "first")}
rows = []
for t in NAMES:
    rows.append((NAMES[t], val(t, "smart"), val(t, "first")))
rows.sort(key=lambda r: r[1] - base["smart"] + r[2] - base["first"])
fig, ax = plt.subplots(figsize=(9.5, 6.4), dpi=150)
h = 0.38
for i, (name, s, f) in enumerate(rows):
    ax.barh(i - h / 2, s, height=h - 0.04, color=BLUE, edgecolor="white", linewidth=2, label="Good-picks player" if i == 0 else None)
    ax.barh(i + h / 2, f, height=h - 0.04, color=ORANGE, edgecolor="white", linewidth=2, label="First-pick player" if i == 0 else None)
    ax.text(s + 0.8, i - h / 2, "%.0f%%" % s, va="center", fontsize=9)
    ax.text(f + 0.8, i + h / 2, "%.0f%%" % f, va="center", fontsize=9)
for p, c in (("smart", BLUE), ("first", ORANGE)):
    ax.axvline(base[p], color=c, linestyle=(0, (4, 3)), linewidth=1.5)
    ax.text(base[p], -0.9, "no twist %.0f%%" % base[p], color=TEXT2, fontsize=9, ha="center")
ax.set_yticks(range(len(rows)))
ax.set_yticklabels([r[0] for r in rows])
ax.invert_yaxis()
ax.set_xlim(0, 85)
ax.set_xlabel("Summit rate with this twist alone (300 runs on different mountains, Grade 0)")
ax.grid(axis="x", color=GRID)
ax.set_axisbelow(True)
for s in ("top", "right", "left"):
    ax.spines[s].set_visible(False)
ax.tick_params(axis="y", length=0)
fig.suptitle("Daily twists sit close to a normal run; Long Light was far too kind", x=0.01, ha="left", fontsize=13, fontweight="bold")
ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.0), ncol=2, frameon=False)
fig.tight_layout(rect=(0, 0, 1, 0.95))
fig.savefig(out)
print("written", out)
