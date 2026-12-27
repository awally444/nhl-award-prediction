"""
Script to merge statistics (stats, advstats, misc)
from years 16_17 to 22_23 into one file per award
(MVP, norris, rookie, selke)

Input:  data/raw/<year><name>.csv    e.g. data/raw/16_17stats.csv, data/raw/16_17MVP.csv
Output: data/merged/<award>.csv and data/merged/22_23combined.csv
"""

#%%
import os
import pandas as pd

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data", "raw")
OUT_DIR = os.path.join(BASE_DIR, "data", "merged")

years = ['16_17', '17_18', '18_19', '19_20', '20_21', '21_22', '22_23']
names = ['stats', 'advstats', 'miscstats']
awards = ['MVP', 'norris', 'rookie', 'selke']
#%%
def load_csv(name):
    """
    Reads a csv from DATA_DIR and standardises the player key column
    """
    df = pd.read_csv(os.path.join(DATA_DIR, name))
    df.rename(columns={'Player-additional': 'key', '-9999': 'key'}, inplace=True)
    df.drop_duplicates(subset=["key"], keep="first", inplace=True)
    return df

def merge_left(left, right):
    """
    Left merge on key and drop the duplicated columns pandas suffixed with _y
    """
    df = pd.merge(left, right, how="left", on="key", suffixes=["", "_y"])
    return df.drop(df.filter(regex='_y$').columns, axis=1)

#%%
# 1) combine the stats, advstats, miscstats for each year
df_years = []
for year in years:
    dfs = [load_csv(year + name + ".csv").assign(year=year) for name in names]
    df_y = dfs[0]
    for df in dfs[1:]:
        df_y = merge_left(df_y, df)
    df_years.append(df_y)

current_season_df = df_years[-1]

#%%
# 2) add each award's voting to that year's stats (all years except current season)
# 3) concat the years to make one long dataframe per award
award_dfs = []
for award in awards:
    dfs = []
    for yr, df_yr in zip(years[:-1], df_years[:-1]):
        dfs.append(merge_left(df_yr, load_csv(yr + award + ".csv")))
    award_dfs.append((award, pd.concat(dfs, axis=0, ignore_index=True)))

#%%
# save the award dataframes and the current season stats
os.makedirs(OUT_DIR, exist_ok=True)

for award, df in award_dfs:
    df.to_csv(os.path.join(OUT_DIR, award + ".csv"), index=False)

current_season_df.to_csv(os.path.join(OUT_DIR, "22_23combined.csv"), index=False)
#%%
