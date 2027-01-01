"""Independent checks for Stage 2. Run after Rscript analysis.R."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

import numpy as np
import pandas as pd

root = Path("output/analysis")
models = pd.read_csv(root / "regressions.csv")
groups = pd.read_csv(root / "coverage.csv")
assert len(models) == 22 and len(groups) == 44
assert "region" not in set(groups.field)
assert not models.duplicated(["sample", "outcome", "x"]).any()
assert not groups.duplicated(["sample", "response", "field"]).any()


def check_plot(stem):
    pdf = stem.with_suffix(".pdf").read_bytes()
    assert pdf.startswith(b"%PDF-") and b"%%EOF" in pdf[-100:], stem


for sample in models["sample"].unique():
    folder = root / sample
    ext = ".csv.gz" if sample == "missing_metacritic" else ".csv"
    d = pd.read_csv(Path("output") / f"{sample}{ext}", parse_dates=["released"],
                    keep_default_na=False, na_values=[""], float_precision="round_trip")
    d["gap"] = 20*d.rating - d.metacritic
    d["absolute_gap"] = d.gap.abs()
    d["player100"] = 20*d.rating
    d["days"] = (d.released - pd.Timestamp("1972-11-29")).dt.days
    for row in models[models["sample"] == sample].itertuples():
        stem = folder / f"{row.outcome}_by_{row.x}"
        check_plot(stem)
        data = d[[row.x, row.outcome]].dropna()
        x, y = data.to_numpy().T
        assert len(x) == row.n and row.n + row.excluded == len(d)
        np.testing.assert_allclose(np.polyfit(x, y, 1), [row.slope, row.intercept], atol=1e-9)
        np.testing.assert_allclose(np.corrcoef(x, y)[0, 1]**2, row.r2, atol=1e-10)
        flags = pd.read_csv(f"{stem}_flags.csv")
        assert (flags.influential | flags.large_residual).all()
        assert flags.influential.sum() == row.influential
    for row in groups[groups["sample"] == sample].itertuples():
        stem = folder / f"{row.response}_by_{row.field}"
        check_plot(stem)
        tab = pd.read_csv(f"{stem}.csv", keep_default_na=False).set_index("group")
        assert tab.index.is_unique and len(tab) == row.categories
        assert row.games + row.excluded == len(d)
        assert tab.n.sum() == row.memberships
        assert (tab.q1 <= tab["median"] + 1e-9).all() and (tab["median"] <= tab.q3 + 1e-9).all()
        if row.field == "studio":
            assert row.games == d[row.response].count()
            continue
        field = dict(genre="genres", esrb="esrb_rating", tag="tags", mode="primary_mode").get(row.field, row.field)
        category = d[field].str.split("|", regex=False).explode()
        if field == "tags":
            category = category[~category.str.contains("single[ -]?player|multi[ -]?player", case=False, na=False)]
        if field == "esrb_rating":
            category = category.str.extract(r'"name":"([^"]+)"', expand=False)
        pairs = pd.DataFrame({"id": category.index, "g": category.str.strip().values}).dropna()
        pairs = pairs[pairs.g != ""].drop_duplicates()
        pairs["y"] = d.loc[pairs.id, row.response].values
        grouped = pairs.dropna().groupby("g").y
        assert set(tab.index) == set(grouped.size().index), stem
        np.testing.assert_allclose(tab.n, grouped.size().loc[tab.index])
        np.testing.assert_allclose(tab["median"], grouped.median().loc[tab.index], atol=1e-9)
    if sample == "df":
        dev = pd.read_csv(folder / "developer_lookup.csv").set_index("developer")
        assert (dev.loc[["Monolith Soft", "Intelligent Systems"], "studio"] == "Nintendo").all()
        assert dev.loc["Valve Software", "studio"] == "Valve"
print("Verified all 22 regressions and 44 category outputs.")

# Keep paths unique across samples when importing into Overleaf.
plots = [root / "thresholds.pdf"]
if (root / "mode_trends.pdf").exists():
    plots.append(root / "mode_trends.pdf")
for sample in models["sample"].unique():
    plots.extend(sorted(p for p in (root / sample).glob("*.pdf") if "_by_region" not in p.name and not p.name.startswith("reviews_count_")))
with ZipFile(root / "figures.zip", "w", compression=ZIP_DEFLATED) as archive:
    for plot in plots:
        check_plot(plot)
        archive.write(plot, "figures/" + plot.relative_to(root).as_posix())
with ZipFile(root / "figures.zip") as archive:
    assert archive.testzip() is None
print(f"Packaged {len(plots)} PDFs for Overleaf.")
