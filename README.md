# NHL Award Prediction

A completed historical study of NHL award voting: how well do player statistics explain voter support, and can a model trained on past seasons predict the next award winners? The case study presented is the **Norris Trophy** (best defenceman). The models are trained on 2016/17 to 2021/22 season data and tested on the held-out 2022/23 season. The models predict the voting share for each player based on several predictors. The players are presented in ordered voting share, with the highest voting share predicted to win the award. 

The models were trained with data fetched from Hockey-Reference.com and NHL.com dated on 2023-02-09, with predictions based on data from this date.

## Question

Which player statistics best explain voter support for an NHL award, and can a model trained on past seasons predict the next one?

- **Response:** each player's share of the maximum possible voting points in a season (`prop_of_votes`)
- **Predictors:** traditional box-score stats (goals, assists, +/-, time on ice, penalties), advanced metrics (Corsi, Fenwick, goals created, offensive point shares), and goalie/team context
- **Question of interest:** do media votes track advanced metrics or traditional stats more closely?

## Status -- Complete

Historical study of Norris Trophy voting, 2016-17 to 2022-23; not maintained as a current-season predictor. `merging_data.py` and `clean_data.py` build the cleaned data. `projectAnalysis.R` runs the model comparison and produces the 2022-23 Norris ranking. `make_prediction_table.py` builds the table below. The R analysis is a lightly tidied script built in 2023, kept as the record of the analysis; the Python pipeline carries the data-preparation code.


## Data

Season data came from Hockey-Reference.com and NHL.com:

- Player statistics (standard, advanced and miscellaneous) for each season from 2016-17 to 2022-23
- Voting results for the Norris, Hart (MVP), Selke and Calder (rookie) trophies
- All-Star team selections (collected but not modeled)

The raw data is not included in this repository. The raw files are not redistributed here but the tables below state exactly where each file came from and the naming format the scripts expect, so the dataset can be re-built from the original. Place the source files in `data/raw/` using the naming format `<season><type>.csv`, for example `16_17stats.csv` or `16_17norris.csv`. The scripts write to `data/merged/` and `data/clean/`.


### Where the files come from

Files marked "not in repo" are git-ignored, so you need to add them yourself.

| File | Location | Source | Created by |
|---|---|---|---|
| Season stats and award votes, 2016-17 to 2022-23 | `data/raw/` (not in repo) | Hockey-Reference.com, downloaded by hand | Manual download |
| Official 2022-23 Norris voting results | `data/final_voting_2022_23_norris.csv` (not in repo) | Norris voting table, copied by hand | Manual copy |
| Merged season tables | `data/merged/` (not in repo) | Above | `merging_data.py` |
| Cleaned model inputs | `data/clean/` (not in repo) | Above | `clean_data.py` |
| File dates and hashes | `data/metadata.json` (not in repo) | Above | `write_metadata.py` |
| 2022-23 Norris predictions | `outputs/norris_2022_23_predictions.csv` | Model | `projectAnalysis.R` |
| Norris plots | `outputs/norris_plots.pdf` | Model | `projectAnalysis.R` |
| Prediction table and summary | `outputs/norris_2022_23_table.md` and this README | Above | `make_prediction_table.py` |

### Reproducing the results

Run these from the project root, after the setup steps below:

1. Put the raw files in `data/raw/`.
2. Put the official voting results in `data/final_voting_2022_23_norris.csv`.
3. Build the cleaned data: `python merging_data.py`, then `python clean_data.py`, then `python write_metadata.py`.
4. Run the model: `Rscript projectAnalysis.R`.
5. Build the table: `python make_prediction_table.py`.

## Pipeline

| Step | Script | What it does |
|---|---|---|
| 1. Merge | `merging_data.py` | Joins the three stats files per season, adds each award's voting results, and stacks seasons into one table per award. Reads `data/raw/`, writes `data/merged/`. |
| 2. Clean | `clean_data.py` | Filters to eligible players (40+ games; defencemen only for the Norris), drops redundant and sparse columns, moves `year` to the front and fills missing votes with 0. Also cleans the 2022-23 season the same way for prediction. Reads `data/merged/`, writes `data/clean/`. |
| 3. Model | `projectAnalysis.R` | Exploratory analysis, a player-level train/test split, and model comparison (see below). Predicts the 2022-23 Norris ranking. |

### Setup

Python (3.9 or newer):

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

R (4.x):

```bash
Rscript install_r_packages.R
```

Run the scripts in order from the project root:

```bash
python merging_data.py
python clean_data.py
python write_metadata.py    # records source, row counts, hashes and fetch dates in data/metadata.json
Rscript projectAnalysis.R   # or open in RStudio
```

## Models

All models use the same train/test split (80/20, seed 42). Test mean squared error (MSE) on the proportion-of-votes response:

| Model | Test MSE |
|---|---|
| Baseline (predict training mean) | 0.0058 |
| Linear regression | 0.0058 |
| LASSO regression | 0.0058 |
| Beta regression | 0.0059 |
| Decision tree | 0.0040 |
| k-nearest neighbors (k = 4) | 0.0051 |
| Random forest (mtry = 19) | 0.0036 |

The linear models barely improve on the naive baseline in MSE; the random forest's test MSE is roughly 38% below it.
The random forest had the lowest test error. Its training error (0.00055) is much lower than its test error, so it overfits to some degree.

## Key findings

- Players who received votes had clearly higher goals, assists and goals created than players who received none.
- Offensive statistics are highly correlated with each other (goals, assists, points, goals created), so several were removed to reduce multicollinearity.
- Corsi and goals created were noticeably higher for players who received votes. Their added predictive value has not been formally tested.

## 2022-23 Norris: model vs. official voting

The model was trained on 2016-17 to 2021-22 and scored the 2022-23 season. The 2022-23 input is a partial-season snapshot (no player has more than 65 of 82 games), so this is a rough check, not a final test.

<!-- summary:start -->
- All 19 players who received votes appear in the model output.
- Top model pick correct: yes (Erik Karlsson; official winner Erik Karlsson).
- Rank correlation with the official order across the 19 voted players: 0.69 (Spearman).
- Overlap with the official top-k: 1 of 3, 2 of 5, 7 of 10.
<!-- summary:end -->

Spearman correlation is an agreement on ordering and ignores the size of voting shares, where a 1 would be identical order.

## Limitations

- Only six seasons of voting data, and 2020-21 had a reduced voting panel (about 100 voters instead of 200+).
- Player-seasons from the same player appear in both the training and test sets, so test error is likely optimistic.
- The 2022-23 prediction is from the data retrieval date (Feb, 2023) and not from full season stats. The Random Forest was trained on full seasons. Counting Stats such as G, A, PTS read low relative to training, biasing predicted vote shares downward. The ranking is the meaningful output, not the actual voting share. Training on per-game data could help with this issue.

## Tools

Python (pandas) for data preparation. R (tidyverse, caret, randomForest, glmnet, betareg, rpart) for analysis and modeling.

## Predictions

<!-- table:start -->
| Model rank | Player | Predicted vote share | Official place | Official vote share |
| --- | --- | --- | --- | --- |
| 1 | Erik Karlsson | 0.2907 | 1 | 0.8087 |
| 2 | Rasmus Dahlin | 0.2629 | 8 | 0.1337 |
| 3 | Dougie Hamilton | 0.2324 | 6 | 0.1378 |
| 4 | Quinn Hughes | 0.2172 | 9 | 0.0515 |
| 5 | Josh Morrissey | 0.1963 | 5 | 0.1719 |
| 6 | Adam Fox | 0.1913 | 2 | 0.5740 |
| 7 | Tyson Barrie | 0.1792 | - | - |
| 8 | Roman Josi | 0.1186 | - | - |
| 9 | Brent Burns | 0.0641 | 10 | 0.0209 |
| 10 | Calen Addison | 0.0459 | - | - |
| 11 | Cale Makar | 0.0455 | 3 | 0.2821 |
| 12 | Morgan Rielly | 0.0408 | - | - |
| 13 | Vince Dunn | 0.0391 | 11 | 0.0158 |
| 14 | Miro Heiskanen | 0.0380 | 7 | 0.1372 |
| 15 | Charlie McAvoy | 0.0254 | 18 | 0.0005 |
| 16 | Drew Doughty | 0.0192 | 18 | 0.0005 |
| 17 | Hampus Lindholm | 0.0184 | 4 | 0.2464 |
| 18 | Brandon Montour | 0.0178 | 12 | 0.0046 |
| 19 | Evan Bouchard | 0.0151 | - | - |
| 20 | MacKenzie Weegar | 0.0118 | - | - |
| 21 | Shea Theodore | 0.0107 | - | - |
| 22 | Jared Spurgeon | 0.0072 | 13 | 0.0046 |
| 23 | Mikhail Sergachev | 0.0057 | 16 | 0.0020 |
| 24 | Rasmus Andersson | 0.0044 | - | - |
| 25 | Juuso Valimaki | 0.0033 | - | - |
| 28 | Jaccob Slavin | 0.0025 | 17 | 0.0015 |
| 35 | Devon Toews | 0.0016 | 14 | 0.0036 |
| 45 | Victor Hedman | 0.0003 | 15 | 0.0026 |
<!-- table:end -->

The model ranks better than it calibrates. Has Karlsson at 0.29 vs actual 0.81. Award voting is winner-take-most, so actual shares are far more concentrated than a regression style prediction. 

## Author

Alex Wall 
