"""
Builds the 2022-23 Norris prediction table and summary.

Inputs:
  outputs/norris_2022_23_predictions.csv     (written by projectAnalysis.R)
  data/final_voting_2022_23_norris.csv       (official voting results)

Outputs:
  outputs/norris_2022_23_table.md            (the table on its own)
  README.md                                  (table and summary between the markers)
"""

#%%
import os
import re

import pandas as pd

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
PRED_PATH = os.path.join(BASE_DIR, "outputs", "norris_2022_23_predictions.csv")
OFFICIAL_PATH = os.path.join(BASE_DIR, "data", "final_voting_2022_23_norris.csv")
TABLE_PATH = os.path.join(BASE_DIR, "outputs", "norris_2022_23_table.md")
README_PATH = os.path.join(BASE_DIR, "README.md")
TOP_N = 25

TABLE_START, TABLE_END = "<!-- table:start -->", "<!-- table:end -->"
SUMMARY_START, SUMMARY_END = "<!-- summary:start -->", "<!-- summary:end -->"

#%%
def build_frame():
    pred = pd.read_csv(PRED_PATH)
    pred = pred.sort_values("predict_norris", ascending=False).reset_index(drop=True)
    pred["model_rank"] = pred.index + 1
    pred = pred.rename(columns={"predict_norris": "predicted_share"})

    official = pd.read_csv(OFFICIAL_PATH)
    voted = set(official["Player"])
    missing = voted - set(pred["Player"])
    if missing:
        raise ValueError(f"Voted players not in model output: {sorted(missing)}")

    merged = pred.merge(official[["Player", "Place", "Vote_share"]], on="Player", how="outer")
    keep = (merged["model_rank"] <= TOP_N) | merged["Place"].notna()
    return merged[keep].sort_values("model_rank").reset_index(drop=True), pred, official

#%%
def make_table(frame):
    lines = [
        "| Model rank | Player | Predicted vote share | Official place | Official vote share |",
        "| --- | --- | --- | --- | --- |",
    ]
    for _, r in frame.iterrows():
        place = "-" if pd.isna(r["Place"]) else str(int(r["Place"]))
        official = "-" if pd.isna(r["Vote_share"]) else f"{r['Vote_share']:.4f}"
        lines.append(
            f"| {int(r['model_rank'])} | {r['Player']} | {r['predicted_share']:.4f} | {place} | {official} |"
        )
    return "\n".join(lines)

#%%
def make_summary(pred, official):
    both = official.merge(pred[["Player", "model_rank"]], on="Player")
    rho = both["Place"].rank().corr(both["model_rank"].rank())
    top1 = int(pred["Player"].iloc[0] == official.sort_values("Place")["Player"].iloc[0])
    overlap = {k: len(set(pred["Player"][:k]) & set(official.sort_values("Place")["Player"][:k])) for k in (3, 5, 10)}
    winner = official.sort_values("Place")["Player"].iloc[0]
    return "\n".join([
        f"- All {len(official)} players who received votes appear in the model output.",
        f"- Top model pick correct: {'yes' if top1 else 'no'} ({pred['Player'].iloc[0]}; official winner {winner}).",
        f"- Rank correlation with the official order across the {len(both)} voted players: {rho:.2f} (Spearman).",
        f"- Overlap with the official top-k: {overlap[3]} of 3, {overlap[5]} of 5, {overlap[10]} of 10.",
    ])

#%%
def replace_block(text, start, end, body):
    pattern = re.compile(re.escape(start) + r".*?" + re.escape(end), re.DOTALL)
    if not pattern.search(text):
        raise ValueError(f"Marker {start} not found in README")
    return pattern.sub(lambda _: f"{start}\n{body}\n{end}", text)

#%%
def main():
    frame, pred, official = build_frame()
    table = make_table(frame)
    summary = make_summary(pred, official)

    with open(TABLE_PATH, "w") as f:
        f.write(table + "\n")

    with open(README_PATH) as f:
        readme = f.read()
    readme = replace_block(readme, TABLE_START, TABLE_END, table)
    readme = replace_block(readme, SUMMARY_START, SUMMARY_END, summary)
    with open(README_PATH, "w") as f:
        f.write(readme)

    print(f"Wrote {TABLE_PATH} ({len(frame)} rows) and updated README.md")

#%%
if __name__ == "__main__":
    main()
