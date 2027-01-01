"""Run from the project root with python -m data_cleaning.cleaning."""
import gzip
from pathlib import Path
import shutil

import pandas as pd

if __package__:
    from .gameplay import classify_modes
else:  # Direct execution from an editor or IPython.
    from gameplay import classify_modes

CLEANING_DIR = Path(__file__).resolve().parent
ROOT = CLEANING_DIR.parent
SOURCE = CLEANING_DIR / "videogames_data.csv"
COLUMNS = [
    "id", "name", "released", "rating", "ratings_count", "metacritic",
    "platform", "stores", "developers", "genres", "tags",
    "esrb_rating", "game_series_count",
]
THRESHOLDS = (5, 10, 30, 50, 100)


def clean(raw, historical_ids):
    frame = raw.rename(columns={"platforms": "platform"})[COLUMNS].copy()
    for col in ("ratings_count", "rating", "metacritic"):
        frame[col] = pd.to_numeric(frame[col], errors="raise")
    frame["released"] = pd.to_datetime(frame.released, errors="coerce")
    # Positive gaps mean players scored the game higher on a 100-point scale.
    frame["rating_review_difference"] = 20 * frame.rating - frame.metacritic
    frame["historical"] = frame.id.isin(historical_ids)
    return frame


def split_scores(frame):
    """Partition every source row by Metacritic first, then player score."""
    covered = frame.metacritic.notna()
    rated = frame.rating.notna()
    return (
        frame.loc[covered & rated].reset_index(drop=True),
        frame.loc[~covered].reset_index(drop=True),
        frame.loc[covered & ~rated].reset_index(drop=True),
    )


def sample(frame, minimum):
    keep = frame.ratings_count >= minimum
    return frame.loc[keep].reset_index(drop=True)


def load_data():
    if not SOURCE.exists():
        if __package__:
            from .csv_source import fetch_source
        else:
            from csv_source import fetch_source
        fetch_source(SOURCE)
    audit = pd.read_csv(CLEANING_DIR / "historical_audit.csv")
    if not audit.id.is_unique or not audit.decision.isin(
        ["historical", "borderline", "exclude"]
    ).all():
        raise ValueError("Check the audit file for duplicate IDs or invalid decisions.")
    ids = audit.loc[audit.decision == "historical", "id"]
    columns = ["platforms" if c == "platform" else c for c in COLUMNS]
    # Read only the required columns. No participation or date filter applies.
    frames = []
    total = 0
    with pd.read_csv(SOURCE, usecols=columns, chunksize=16384, keep_default_na=False,
                     na_values=[""], float_precision="round_trip") as batches:
        for batch in batches:
            total += len(batch)
            frames.append(clean(batch, ids))
    frame = pd.concat(frames, ignore_index=True)
    if not frame.id.is_unique or not audit.id.isin(frame.id).all():
        raise ValueError("Check source IDs and historical_audit.csv against the snapshot.")
    print(f"Source: {total:,} rows")
    return frame


def compress_exclusions(path):
    """Keep the full local CSV and a reproducible Git-sized copy."""
    with path.open("rb") as source, path.with_suffix(".csv.gz").open("wb") as target:
        with gzip.GzipFile(filename="", fileobj=target, mode="wb", mtime=0, compresslevel=6) as gz:
            shutil.copyfileobj(source, gz)


def export(tables):
    output = ROOT / "output"
    output.mkdir(exist_ok=True)
    summary = []
    for name, table in tables.items():
        path = output / f"{name}.csv"
        table.to_csv(path, index=False, date_format="%Y-%m-%d")
        if name == "missing_metacritic":
            compress_exclusions(path)
        paired = table.rating_review_difference.notna()
        summary.append(dict(sample=name, games=len(table), paired=paired.sum(),
                            dated_pairs=(paired & table.released.notna()).sum(),
                            historical=table.historical.sum(),
                            historical_pairs=(paired & table.historical).sum()))
    counts = pd.DataFrame(summary)
    counts.to_csv(output / "summary.csv", index=False)
    print(counts.to_string(index=False))


if __name__ == "__main__":
    games = load_data()
    modes = classify_modes(games)
    games["primary_mode"] = modes.primary_mode
    df, missing_metacritic, missing_player_rating = split_scores(games)
    df_1, df_2, df_3, df_4, df_5 = [sample(df, n) for n in THRESHOLDS]
    export(dict(df=df, missing_metacritic=missing_metacritic,
                missing_player_rating=missing_player_rating,
                df_1=df_1, df_2=df_2, df_3=df_3, df_4=df_4, df_5=df_5))
    audit = games[["id", "name", "ratings_count", "rating", "metacritic"]].join(modes)
    audit.sort_values("ratings_count", ascending=False).to_csv(
        ROOT / "output" / "mode_audit.csv", index=False, encoding="utf-8-sig"
    )
