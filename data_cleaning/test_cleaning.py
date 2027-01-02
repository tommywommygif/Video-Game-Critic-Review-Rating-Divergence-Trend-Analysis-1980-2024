"""Run with python -m unittest."""
import gzip
import unittest

import pandas as pd

from .cleaning import COLUMNS, ROOT, SOURCE, THRESHOLDS, clean, sample, split_scores
from .gameplay import classify_modes


class CleaningTests(unittest.TestCase):
    def test_primary_experience_overrides_tags(self):
        examples = pd.DataFrame({
            "id": [326243, 865, 455597, 423944, 997548, 50778, -1],
            "name": ["Elden Ring", "Call of Duty: Black Ops", "It Takes Two",
                     "Call of Duty: Modern Warfare 2 Campaign Remastered",
                     "Elden Ring Nightreign", "A Way Out", "Unknown"],
            "tags": ["Multiplayer", "Singleplayer", "Multiplayer", "Multiplayer",
                     "Singleplayer", "Multiplayer", None],
            "genres": [None] * 7,
        })
        self.assertEqual(classify_modes(examples).primary_mode.tolist(), [
            "singleplayer", "multiplayer", "both/other", "singleplayer",
            "multiplayer", "both/other", "both/other",
        ])

    def test_rating_count_and_missing_scores(self):
        raw = pd.DataFrame({
            "id": range(8),
            "ratings_count": [0, 1, None, 5, 50, 4, 60, 100],

            "rating": [4] * 8,
            "metacritic": [75] * 7 + [None],
        }).reindex(columns=COLUMNS).rename(columns={"platform": "platforms"})
        raw["reviews_count"] = [1, 0, 1, None, 5, 100, 5, 100]
        frame = clean(raw, [3])
        self.assertEqual(frame.id.tolist(), list(range(8)))
        self.assertNotIn("reviews_count", frame.columns)
        self.assertEqual(frame.rating_review_difference.iloc[0], 5)
        self.assertTrue(pd.isna(frame.rating_review_difference.iloc[-1]))
        self.assertEqual(frame.loc[frame.historical, "id"].tolist(), [3])
        self.assertEqual(frame.columns.tolist(), COLUMNS + [
            "rating_review_difference", "historical"])
        paired, missing, _ = split_scores(frame)
        self.assertEqual(paired.id.tolist(), [1, 3, 4, 5, 6])
        self.assertEqual(missing.id.tolist(), [7])
        self.assertEqual(sample(paired, 5).id.tolist(), [3, 4, 6])
        self.assertTrue(sample(paired, 100).empty)

    def test_missing_scores_are_separated_once(self):
        frame = pd.DataFrame({"id": range(4), "rating": [4, None, 4, None],
                              "metacritic": [90, 90, None, None],
                              "ratings_count": [1, 0, None, None]})
        paired, missing_critic, missing_player = split_scores(frame)
        self.assertEqual(paired.id.tolist(), [0])
        self.assertEqual(missing_critic.id.tolist(), [2, 3])
        self.assertEqual(missing_player.id.tolist(), [1])

    def test_threshold_boundaries(self):
        self.assertEqual(THRESHOLDS, (5, 10, 30, 50, 100))
        for n in THRESHOLDS:
            frame = pd.DataFrame({"ratings_count": [n, n-1, n],
                                  "id": [1, 2, 3]})
            self.assertEqual(sample(frame, n).id.tolist(), [1, 3])


@unittest.skipUnless(SOURCE.is_file(), "Run python -m data_cleaning.cleaning for export tests")
class ExportTests(unittest.TestCase):
    """Derive expected membership directly from the original CSV file."""

    fields = ["id", "ratings_count", "rating", "metacritic"]

    @classmethod
    def setUpClass(cls):
        raw = pd.read_csv(SOURCE, usecols=cls.fields, float_precision="round_trip")[cls.fields]
        cls.eligible = raw
        audit = pd.read_csv(ROOT / "output" / "mode_audit.csv", usecols=["id", "primary_mode"])
        cls.modes = audit.set_index("id").primary_mode

    def test_mode_audit(self):
        self.assertTrue(self.modes.index.is_unique)
        self.assertEqual(set(self.modes.index), set(self.eligible.id))
        self.assertEqual(self.modes[326243], "singleplayer")
        self.assertEqual(self.modes[455597], "both/other")
        self.assertEqual(self.modes[865], "multiplayer")

    def check_export(self, name, expected):
        path = ROOT / "output" / f"{name}.csv"
        actual = pd.read_csv(path, float_precision="round_trip",
                             usecols=self.fields + ["rating_review_difference", "primary_mode"])
        self.assertTrue(actual.primary_mode.isin(["singleplayer", "multiplayer", "both/other"]).all())
        pd.testing.assert_series_equal(actual.primary_mode, actual.id.map(self.modes), check_names=False)
        self.assertTrue(actual.id.is_unique, f"Duplicate IDs in {name}")
        # Compare counts and scores by ID, including the locations of nulls.
        pd.testing.assert_frame_equal(
            actual[self.fields].set_index("id").sort_index(),
            expected.set_index("id").sort_index(),
            check_exact=True,
            check_dtype=False,
        )
        pd.testing.assert_series_equal(
            actual.rating_review_difference,
            20 * actual.rating - actual.metacritic,
            check_names=False,
        )

    def test_complete_samples(self):
        paired = self.eligible.dropna(subset=["rating", "metacritic"])
        self.check_export("df", paired.loc[paired.ratings_count >= 1])
        cutoffs = {"df_1": 5, "df_2": 10, "df_3": 30, "df_4": 50, "df_5": 100}
        for name, cutoff in cutoffs.items():
            with self.subTest(table=name, minimum=cutoff):
                keep = paired.ratings_count >= cutoff
                self.check_export(name, paired.loc[keep])

    def test_missing_metacritic(self):
        # Includes games missing both scores.
        self.check_export("missing_metacritic", self.eligible[self.eligible.metacritic.isna()])

    def test_published_exclusion_file(self):
        path = ROOT / "output" / "missing_metacritic.csv"
        with path.open("rb") as local, gzip.open(path.with_suffix(".csv.gz"), "rb") as published:
            while chunk := local.read(1024 * 1024):
                self.assertTrue(chunk == published.read(len(chunk)))
            self.assertEqual(published.read(1), b"")

    def test_missing_player_rating(self):
        keep = self.eligible.rating.isna() & self.eligible.metacritic.notna()
        self.check_export("missing_player_rating", self.eligible.loc[keep])
