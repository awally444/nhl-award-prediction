"""
Script to clean merged csv files for each award

*.csv files for each award has statistics and voting history
from 16_17 season to 21_22 season for awards
Selke
Norris
Rookie
MVP
"""

#%%
import pandas as pd
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
IN_DIR = os.path.join(BASE_DIR, "data", "merged")
OUT_DIR = os.path.join(BASE_DIR, "data", "clean")

# longer version with description of each predictor name
preds2names =  {
    "Player": "player's name",
    "Tm": "current team of season",
    "Pos": "position of the player",
    "Age": "age of player at finale",
    "GP": "games played",
    "G": "all goals",
    "A": "all assists",
    "PTS": "points",
    "+/-": "plus minus",
    "PIM": "penalty minutes",
    "PS": "point shares: an estimate of the number of points contributed by player",
    "EV": "even strength goals",
    "PP": "power play goals",
    "SH": "short handed goals",
    "GW": 'game winning goals',
    "EV.1": "even strength assists",
    "PP.1": "power play assists",
    "SH.1": "short handed assists",
    "S": "shots on goal",
    "S%": "shooting percentage",
    "TOI": "total time on ice (in minutes)",
    "ATOI": "average time on ice (minutes/games played)",
    "BLK": "blocked shots",
    "HIT": "hits",
    "FOW": "faceoff wins",
    "FOL": "faceoff losses",
    "FO%": "faceoff percentage",
    "key": "player id",
    "year": "stats for that season",
    "CF": "corsi for at EV (shots + blocks + misses)",
    "CA": "corsi against at EV (shots + blocks + misses)",
    "CF%": "corsi for % at EV (CF/(CF+CA)",
    "CF% rel": "relative corsi for % at EV (CF% -CF%off)",
    "FF": "fenwick for at EV (shots + misses)",
    "FA": "fenwick against at EV (shots + misses)",
    "FF%": "fenwick for % at EV (FF/(FF+FA))",
    "FF% rel": "relative fenwickfor % at EV (FF% -FF%off)",
    "oiSH%": "team on ice shooting percentage",
    "oiSV%": "team on ice save percentage",
    "PDO": "shooting % + save %",
    "oZS%": "offensive zone start % (oz faceoffs/(oz faceoffs + dz faceoffs)",
    "dZS%": "defensive zone start % (dz faceoffs/(oz faceoffs + dz faceoffs)",
    "TOI/60": "TOI/60 in all situations",
    "TOI(EV)": "TOI/60 at EV",
    "TK": "takeaways",
    "GV": "giveaways",
    "E+/-": "expected +/-' given where shots came from, for and against, while this player was on the ice at even strength.\
        It's based on where the shots are coming from, compared to the league-wide shooting percentage for that shot location.",
    "SAtt." : "total shot attempts in all situations",
    "Thru%": "percentage of shots taken that go on net",
    "GC": "goals created (G+A*0.5)*teamG/(teamG + teamA *0.5)",
    "GC.1": "adjusted goals created (normalized to 82 games, 18 skaters, league avgs of 6 goals/game\
        and 1.67 assists/goal",
    "G.1": "adjusted goals (normalized to 82 games, 18 skaters, league avgs of 6 goals/game\
        and 1.67 assists/goal",
    "A.1": "adjusted as sists created (normalized to 82 games, 18 skaters, league avgs of 6 goals/game\
        and 1.67 assists/goal",
    "PTS.1": "adjusted points created (normalized to 82 games, 18 skaters, league avgs of 6 goals/game\
        and 1.67 assists/goal",
    "GC.2": "unsure",
    "TGF": "total goals for while on ice",
    "PGF": "power play goals while on ice",
    "TGA": "total goals against while on ice",
    "PGA": "power play goals against while on ice",
    "xGF": "expected goals for",
    "xGA": "expected goals against",
    "OPS": "offensive point shares: an estimate of the number of points contributed by a player due to his offense.",
    "DPS": "defensive point shares: an estimate of the number of points contributed by a player due to his defense",
}

def encode_and_bind(original_dataframe, feature_to_encode):
    """
    Creates dummy variables for categorical feature in dataframe
    """
    dummies = pd.get_dummies(original_dataframe[[feature_to_encode]])
    res = pd.concat([original_dataframe, dummies], axis=1)
    res = res.drop([feature_to_encode], axis=1)
    return(res)

def name2idMap(df):
    """
    Creates a dictionary that maps player name to a tuple of (id,year)
    Allows the ability to drop the players name from the analysis
    """
    name2id = {(player,year): id for player,id,year in zip(df['Player'], df.index, df["year"])}
    id2name = {id: (player,year) for player,id,year in zip(df['Player'], df.index, df["year"])}
    return name2id, id2name

def cleanNorris(df, cols2drop):
    mask = (df["Pos"] == "D") & (df["GP"] >= 40) # Keep only defenceman and played more than 40 games
    df_new = df[mask].reset_index(drop=True)  
    df_new = df_new.drop(columns=cols2drop, errors="ignore")  # drop columns
    df_new = df_new.drop(columns=["Pos"]) # position not needed
    df_new = df_new.drop(columns=["FOW", "FOL", "FO%"], errors="ignore")  # faceoffs not used for defensemen
    return df_new

def cleanMVP(df, cols2drop):
    mask = (df["GP"] >= 40)   # played more than 40 games
    df_new = df[mask].reset_index(drop=True)
    # Analysis in R -- import as Factor and this is not needed
    # df_new = encode_and_bind(df_new, "Pos")  # create dummy variables for position
    df_new = df_new.drop(columns=cols2drop, errors="ignore")
    df_new = df_new.drop(columns= ["FO%"])  # already have wins and losses
    return df_new

def cleanSelke(df, cols2drop):
    mask = (df["GP"] >= 40) & (df["Pos"] != "D")  # played more than 40 games and not a D
    df_new = df[mask].reset_index(drop=True)
    # Analysis in R -- import as Factor and this is not needed
    # df = encode_and_bind(df, "Pos")  # create dummy variables for position - LW, C, RW
    df_new = df_new.drop(columns=cols2drop, errors="ignore")
    df_new = df_new.drop(columns= ["FO%"])  # already have wins and losses
    return df_new
#%%
# Do we use name2idMap? Analysis is done in R, so it is currently unused.
#%%
award_files = ["norris.csv", "MVP.csv", "selke.csv", "rookie.csv"]  # filenames to clean data
unused_cols = ["Rk", "Att.", "Made", "Miss", "Pct.", "GPS", "W", "L", "T/O", "GAA", "SV%"]  # not used in the analysis
cols2drop = ["Tm", "S%", "CF%", "FF%", "oiSH%", "oiSV%", "Thru%", "GC.1", "G.1", "A.1", "PTS.1", "GC.2",\
    "TOI/60", "TOI(EV)", "ATOI", "dZS%", "key",
    *unused_cols
]

# award file -> (cleaning function, columns dropped from the 22_23 file, output suffix)
# rookie.csv is not in this table: it only gets the year move and NA fill (pending decision)
award_cleaners = {
    "norris.csv": (cleanNorris, ["year"], "Norris"),
    "MVP.csv": (cleanMVP, ["year"], "MVP"),
    "selke.csv": (cleanSelke, ["year"], "Selke"),
}

def main():
    df22_23 = pd.read_csv(os.path.join(IN_DIR, "22_23combined.csv"))

    for filename in award_files:
        df = pd.read_csv(os.path.join(IN_DIR, filename))

        if filename in award_cleaners:
            clean, extra_drop, suffix = award_cleaners[filename]
            df = clean(df, cols2drop)
            # clean the current season the same way so it matches the training data
            df22_23_clean = clean(df22_23, cols2drop).drop(columns=extra_drop)
            df22_23_clean.to_csv(os.path.join(OUT_DIR, "cleaned_22_23" + suffix + ".csv"), index=False)

        if filename not in award_cleaners:
            df = df.drop(columns=unused_cols, errors="ignore")

        cols2move = df.pop("year")  # move year to the front of the dataframe
        df.insert(1, "year", cols2move)
        df.fillna(0, inplace=True)   # fill in NA's with 0 == 0 votes

        df.to_csv(os.path.join(OUT_DIR, "cleaned_" + filename), index=False)

#%%
if __name__ == "__main__":
    main()
#%%
