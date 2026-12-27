"""Charts for the v0.3 batch-2 cards and gear (BALANCE_V0_3.md step 20).

1. Head to head: every run starts with the new piece (a card given twice,
   so upgraded once) against an existing piece of the same kind.
2. The whole game before and after the batch, at Grade 0 and Grade 4.

Run: python3 new_cards_charts.py RESULTS_DIR OUT_DIR
"""
import json
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

src, out = sys.argv[1], sys.argv[2]
BLUE, ORANGE, TEXT, TEXT2, GRID = "#257de0", "#f47230", "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 10.5, "axes.edgecolor": GRID,
                     "xtick.color": TEXT2, "ytick.color": TEXT, "text.color": TEXT, "axes.labelcolor": TEXT2})


def rate(label, player=None):
    d = json.load(open(os.path.join(src, label + ".json")))["players"]
    if player:
        return d[player]["summit"]
    return (d["smart"]["summit"] + d["first"]["summit"]) / 2.0


PAIRS = [("Tick Marks", "tick_marks", "Quick Feet", "quick_feet"), ("Crescendo", "crescendo", "Send It", "send_it"),
         ("Fixed Line", "fixed_line", "Steady", "steady"), ("Plant Your Feet", "plant_your_feet", "Lock Off", "lock_off"),
         ("Dig Deep", "dig_deep", "Let Go", "let_go"), ("Camp Stove", "camp_stove", "Chalk Bag", "chalk_bag"),
         ("Torn Mitts", "torn_mitts", "Nana June's Rope", "nanas_rope"), ("Worry Beads", "worry_beads", "Prusik Knot", "prusik_knot")]

fig, ax = plt.subplots(figsize=(9.5, 6.0), dpi=150)
h = 0.38
for i, (nn, nid, on, oid) in enumerate(PAIRS):
    a, b = rate("f_" + nid), rate("f_" + oid)
    ax.barh(i - h / 2, a, height=h - 0.04, color=BLUE, edgecolor="white", linewidth=2, label="New piece" if i == 0 else None)
    ax.barh(i + h / 2, b, height=h - 0.04, color=ORANGE, edgecolor="white", linewidth=2, label="Existing piece" if i == 0 else None)
    ax.text(a + 0.8, i - h / 2, "%s %.0f%%" % (nn, a), va="center", fontsize=9)
    ax.text(b + 0.8, i + h / 2, "%s %.0f%%" % (on, b), va="center", fontsize=9, color=TEXT2)
none = rate("f_none")
ax.axvline(none, color=TEXT2, linestyle=(0, (4, 3)), linewidth=1.3)
ax.text(none, -0.85, "neither %.0f%%" % none, color=TEXT2, fontsize=9, ha="center")
ax.set_yticks(range(len(PAIRS)))
ax.set_yticklabels([p[0] for p in PAIRS])
ax.invert_yaxis()
ax.set_xlim(0, 100)
ax.set_xlabel("Summit rate when every run starts with it (both players, 1,200 runs each)")
ax.grid(axis="x", color=GRID)
ax.set_axisbelow(True)
for s in ("top", "right", "left"):
    ax.spines[s].set_visible(False)
ax.tick_params(axis="y", length=0)
fig.suptitle("Each new piece lands within a few points of the one it was tested against", x=0.01, ha="left", fontsize=13, fontweight="bold")
ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.0), ncol=2, frameon=False)
fig.tight_layout(rect=(0, 0, 1, 0.95))
fig.savefig(os.path.join(out, "new_cards_head_to_head.png"))

fig, ax = plt.subplots(figsize=(8.5, 4.6), dpi=150)
groups = [("Good picks, Grade 0", "smart", ""), ("First picks, Grade 0", "first", ""), ("Good picks, Grade 4", "smart", "_g4"), ("First picks, Grade 4", "first", "_g4")]
w = 0.36
for i, (name, p, g) in enumerate(groups):
    b, a = rate("before" + g, p), rate("final_after" + g, p)
    ax.bar(i - w / 2, b, width=w - 0.03, color=ORANGE, edgecolor="white", linewidth=2, label="Before the batch" if i == 0 else None)
    ax.bar(i + w / 2, a, width=w - 0.03, color=BLUE, edgecolor="white", linewidth=2, label="With the batch" if i == 0 else None)
    ax.text(i - w / 2, b + 1, "%.0f%%" % b, ha="center", fontsize=9.5)
    ax.text(i + w / 2, a + 1, "%.0f%%" % a, ha="center", fontsize=9.5)
ax.set_xticks(range(len(groups)))
ax.set_xticklabels([g[0] for g in groups])
ax.set_ylim(0, 80)
ax.set_ylabel("Summit rate (600 runs each)")
ax.grid(axis="y", color=GRID)
ax.set_axisbelow(True)
for s in ("top", "right"):
    ax.spines[s].set_visible(False)
fig.suptitle("Eight more choices, and runs summit as often or a little more", x=0.01, ha="left", fontsize=13, fontweight="bold")
ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.0), ncol=2, frameon=False)
fig.tight_layout(rect=(0, 0, 1, 0.94))
fig.savefig(os.path.join(out, "new_cards_whole_game.png"))
print("written")
