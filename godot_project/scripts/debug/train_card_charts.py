"""Chart for the Train card study (BALANCE_V0_3.md step 18): each version's
plays per run and Long Haul summit rate, good-picks player.

Run: python3 train_card_charts.py RESULTS_DIR OUT.png
"""
import json
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

src, out = sys.argv[1], sys.argv[2]
V = [("v2_0_3", "2 Stamina, +3 each turn (before)"), ("v2_4_3", "2 Stamina, +4 now, +3 each turn"),
     ("v1_2_2", "1 Stamina, +2 now, +2 each turn"), ("v1_0_3", "1 Stamina, +3 each turn"),
     ("v1_3_3", "1 Stamina, +3 now, +3 each turn (chosen)")]
BLUE, TEXT, TEXT2, GRID = "#257de0", "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 11, "axes.edgecolor": GRID,
                     "xtick.color": TEXT2, "ytick.color": TEXT, "text.color": TEXT, "axes.labelcolor": TEXT2})
data = []
for key, label in V:
    r = json.load(open(os.path.join(src, key, key + ".json")))["players"]["smart"]
    data.append((label, r["card_plays_per_run"].get("train", 0.0), r["summit_by_build"].get("haul", 0.0)))
fig, axes = plt.subplots(1, 2, figsize=(11, 4.2), dpi=150, sharey=True)
for ax, idx, xmax, fmt, title in ((axes[0], 1, 2.2, "%.2f", "Plays per run"), (axes[1], 2, 100, "%.0f%%", "Long Haul summit rate")):
    vals = [d[idx] for d in data]
    colors = [BLUE if i in (0, len(data) - 1) else "#9cc3ef" for i in range(len(data))]
    ax.barh(range(len(data)), vals, color=colors, height=0.6, edgecolor="white", linewidth=2)
    for i, v in enumerate(vals):
        ax.text(v + xmax * 0.015, i, fmt % v, va="center", fontsize=10)
    ax.set_xlim(0, xmax)
    ax.set_title(title, loc="left", fontsize=11, color=TEXT2)
    ax.grid(axis="x", color=GRID)
    ax.set_axisbelow(True)
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    ax.tick_params(axis="y", length=0)
axes[0].set_yticks(range(len(data)))
axes[0].set_yticklabels([d[0] for d in data])
axes[0].invert_yaxis()
fig.suptitle("The cheaper Train card that pays at once is played most and helps Long Haul most", x=0.01, ha="left", fontsize=13, fontweight="bold")
fig.text(0.01, 0.01, "Good-picks player, 600 runs per version, Grade 0. All versions use the improved test player.", fontsize=9, color=TEXT2)
fig.tight_layout(rect=(0, 0.04, 1, 0.94))
fig.savefig(out)
print("written", out)
