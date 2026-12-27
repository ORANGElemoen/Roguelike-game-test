"""Chart for The Hum study (BALANCE_V0_3.md step 21): summit rate by the
build each deck ended as, before and after, for both balance players.

Run: python3 hum_study_charts.py RESULTS_DIR OUT.png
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
                     "xtick.color": TEXT2, "ytick.color": TEXT2, "text.color": TEXT, "axes.labelcolor": TEXT2})
BUILDS = [("hum", "The Hum"), ("haul", "Long Haul"), ("edge", "On the Edge"), ("grip", "Iron Grip")]


def load(label):
    return json.load(open(os.path.join(src, label + ".json")))["players"]


fig, axes = plt.subplots(2, 2, figsize=(11, 7.4), dpi=150, sharey=True)
w = 0.38
for row, (grade, b_label, a_label) in enumerate([("Grade 0", "h_base", "final"), ("Grade 4", "g4_base", "g4_final")]):
    before, after = load(b_label), load(a_label)
    for col, (player, pname) in enumerate([("smart", "Good-picks player"), ("first", "First-pick player")]):
        ax = axes[row][col]
        for i, (b, name) in enumerate(BUILDS + [("all", "All runs")]):
            bv = before[player]["summit"] if b == "all" else before[player]["summit_by_build"][b]
            av = after[player]["summit"] if b == "all" else after[player]["summit_by_build"][b]
            ax.bar(i - w / 2, bv, width=w - 0.03, color=ORANGE, edgecolor="white", linewidth=2, label="Before" if i == 0 else None)
            ax.bar(i + w / 2, av, width=w - 0.03, color=BLUE, edgecolor="white", linewidth=2, label="After" if i == 0 else None)
            ax.text(i - w / 2, bv + 1, "%.0f" % bv, ha="center", fontsize=8.5)
            ax.text(i + w / 2, av + 1, "%.0f" % av, ha="center", fontsize=8.5, fontweight="bold" if b == "hum" else "normal")
        ax.set_xticks(range(len(BUILDS) + 1))
        ax.set_xticklabels([n for _, n in BUILDS] + ["All runs"], fontsize=9, color=TEXT)
        ax.set_ylim(0, 95)
        ax.set_title("%s, %s" % (pname, grade), loc="left", fontsize=10.5, color=TEXT)
        ax.grid(axis="y", color=GRID)
        ax.set_axisbelow(True)
        for s in ("top", "right"):
            ax.spines[s].set_visible(False)
        if col == 0:
            ax.set_ylabel("Summit rate (%)")
fig.suptitle("Careful Hum decks summit 48% → 61%, now level with Long Haul", x=0.01, ha="left", fontsize=13, fontweight="bold")
axes[0][0].legend(loc="lower center", bbox_to_anchor=(1.05, 1.12), ncol=2, frameon=False)
fig.tight_layout(rect=(0, 0, 1, 0.93))
fig.savefig(out)
print("written", out)
