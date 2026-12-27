"""Charts for the Pace study (scripts/debug/pace_study.gd): summit rate by
build under three rules, and where each build's metres come from.

Run: python3 pace_study_charts.py RESULTS_DIR OUT_DIR
"""
import json
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

src, out = sys.argv[1], sys.argv[2]
R = {a: json.load(open(os.path.join(src, a + ".json"))) for a in ("base", "pace_off", "pace_x15", "flow_off")}
BUILDS = [("haul", "Long Haul"), ("grip", "Iron Grip"), ("edge", "On the Edge"), ("hum", "The Hum")]
BLUE, ORANGE, AQUA = "#257de0", "#f47230", "#00b894"
TEXT, TEXT2, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 11, "axes.edgecolor": GRID, "axes.labelcolor": TEXT2,
                     "xtick.color": TEXT2, "ytick.color": TEXT, "text.color": TEXT})


def bars(ax, groups, series, xmax, fmt):
    n = len(series)
    h = 0.8 / n
    for si, (label, color, vals) in enumerate(series):
        ys = [gi + (si - (n - 1) / 2) * h for gi in range(len(groups))]
        ax.barh(ys, vals, height=h - 0.06, color=color, label=label, edgecolor="white", linewidth=2)
        for y, v in zip(ys, vals):
            ax.text(v + xmax * 0.012, y, fmt % v, va="center", fontsize=9.5, color=TEXT)
    ax.set_yticks(range(len(groups)))
    ax.set_yticklabels(groups)
    ax.invert_yaxis()
    ax.set_xlim(0, xmax)
    ax.grid(axis="x", color=GRID, linewidth=1)
    ax.set_axisbelow(True)
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    ax.tick_params(axis="y", length=0)


# 1. Summit rate by build, good-picks player, three rules.
fig, ax = plt.subplots(figsize=(8.6, 5.0), dpi=150)
labels = [n for _, n in BUILDS] + ["All runs"]
def col(arm):
    p = R[arm]["players"]["smart"]
    return [p["builds"][b]["summit"] for b, _ in BUILDS] + [p["summit"]]
bars(ax, labels, [("Pace as it is", BLUE, col("base")), ("Pace turned off", ORANGE, col("pace_off")), ("Pace 1.5x stronger", AQUA, col("pace_x15"))], 100, "%.0f%%")
ax.set_xlabel("Summit rate, good-picks player (600 runs per rule, Grade 0)")
ax.set_title("Without Pace, Long Haul decks summit 19% instead of 57%", loc="left", fontsize=13, fontweight="bold", pad=34)
ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.0), ncol=3, frameon=False, fontsize=10)
fig.tight_layout()
fig.savefig(os.path.join(out, "pace_study_summit_by_build.png"))

# 2. Where the metres come from, good-picks player, rules as they are.
fig, ax = plt.subplots(figsize=(8.6, 4.4), dpi=150)
p = R["base"]["players"]["smart"]
bars(ax, [n for _, n in BUILDS], [("From Pace", BLUE, [p["builds"][b]["pace_share"] for b, _ in BUILDS]),
                                  ("From Flow", ORANGE, [p["builds"][b]["flow_share"] for b, _ in BUILDS])], 60, "%.0f%%")
ax.set_xlabel("Share of each build's climbed metres (good-picks player, rules as they are)")
ax.set_title("Pace and Flow power different builds", loc="left", fontsize=13, fontweight="bold", pad=34)
ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.0), ncol=2, frameon=False, fontsize=10)
fig.tight_layout()
fig.savefig(os.path.join(out, "pace_study_metres_sources.png"))
print("charts written")
