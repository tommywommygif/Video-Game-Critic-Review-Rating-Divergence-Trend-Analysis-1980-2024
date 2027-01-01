# Video game critic and player rating divergence, 1980–2024

This project uses regressions and bar charts to explore how critic and player ratings differ across release years, platforms, genres, and gameplay modes in the RAWG video game dataset on Hugging Face.

## Research design and AI assistance

I directed the research design. I chose the questions to investigate, the sample sizes and inclusion criteria, the minimum player-rating thresholds, and the 2006 cutoff. I also decided which analyses to run, including comparisons by gameplay mode and historical significance, and which figures to include in the paper.

I used OpenAI Codex to help implement that design. Codex wrote and revised analysis code, ran regressions and sensitivity checks, generated figures and tables, and checked the results against the saved data. It also helped interpret the statistical results, drafted captions and findings, and prepared the repository for publication.

## Do players and critics disagree more on multiplayer games?

We compare singleplayer and multiplayer games released at a common date and ask whether the rating gap changes at different rates across release years. This question emerged during exploratory analysis of the full sample.

**At the March 2013 reference date, the estimated absolute gap is 1.86 points larger for multiplayer games.** Players also rate those games lower relative to critics. The signed gap is −6.16 points for multiplayer and −2.23 for singleplayer. The difference between the two time trends remains uncertain (interaction p = 0.372).

The comparison covers 3,545 singleplayer and 479 multiplayer games with both scores and a release date. We exclude mixed or uncertain modes from this comparison. The models adjust for release date only, so these associations cannot establish that gameplay mode causes disagreement.

![Estimated player minus critic score by primary gameplay mode](output/analysis/mode_trends.png)

The [RAWG dataset on Hugging Face](https://huggingface.co/datasets/atalaydenknalbant/video-games-dataset/tree/d9f5c486875b6309255b5fb10709480ace0eede7) records scores in one snapshot. The study compares games from different release periods. It cannot tell us how a game's reception changed after launch.

## Getting started

[Paper figures](paper_figures/Paper_figures.pdf) · [Caption drafts](paper_figures/Captions.txt) · [Results](#release-trends-by-primary-mode) · [Cleaning](#reproduce-the-samples) · [Analysis workflow](#computation-and-audit-trail)

The [cleaned samples](output/) are included. To rebuild the paper figures from the base sample, run the following command from the repository root with R and Cairo graphics support.

~~~powershell
Rscript --vanilla paper_figures/build.R
~~~

Start with the [findings and interpretation](paper_figures/Findings.md). The build writes five standalone PDFs to [overleaf/](paper_figures/overleaf/), refreshes the tables and regression appendix in [Captions.txt](paper_figures/Captions.txt), and keeps the 11-page reference collection separate. The historical figure is a separate two-panel PDF. The build replaces the marked regression appendix, so keep manual caption edits outside that block.

Upload the five PDFs to your Overleaf project. With the graphicx package loaded, use `\includegraphics[width=\linewidth]{signed_2006.pdf}` and substitute each filename. The folder contains graphics only. An editable [LaTeX version of the threshold table](paper_figures/decade_changes.tex) is available separately.

| Location | Contents |
|---|---|
| [data_cleaning/](data_cleaning/) | Python pipeline, classification rules, manual decisions and tests |
| [output/](output/) | Cleaned samples, sample counts and selected [analysis outputs](output/analysis/) |
| [paper_figures/](paper_figures/) | Figure builder, caption drafts, tables and publication graphics |
| Repository root | R models, [studio mappings](studio_rules.csv), [analysis checks](check_analysis.py) and [Python dependencies](requirements.txt) |

## Explore the data

Start with the [5,827 paired games](output/df.csv) or [sample counts](output/summary.csv). All eight cleaned tables are in [output](output/). The five numbered samples apply increasing minimums to the number of player ratings. The two missing-score files preserve records excluded from the paired comparison. Each CSV uses UTF-8, a header row and blank fields for missing values. Multi-valued fields use a vertical bar within a cell.

## Release trends by primary mode

The [R script](mode_trends.R) uses only df.csv. It excludes 1,799 both/other games and four games with no date. It estimates separate lines for 3,545 singleplayer and 479 multiplayer games. All intervals are 95% HC3 intervals. The graph labels calendar years while the regression measures elapsed days since November 29, 1972 divided by 3,652.5.

The estimated signed gap fell by 2.56 points per decade for singleplayer games and 1.67 for multiplayer games. The [interaction test](output/analysis/mode_interactions.csv) estimates the multiplayer slope minus the singleplayer slope at +0.88 points per decade (−1.06 to +2.83, p = 0.372). Restricting both groups to [overlapping dates](output/analysis/mode_shared_window.csv) gives +0.71 (p = 0.476). The absolute-gap slope difference is also uncertain (+0.49, p = 0.466).

The [estimated levels](output/analysis/mode_levels.csv) differ at the mean release date within the overlap, approximately March 2013. The signed gaps are −2.23 for singleplayer and −6.16 for multiplayer. The multiplayer estimate is 3.93 points lower (95% interval for the difference −4.95 to −2.90). Its estimated absolute gap is 1.86 points larger (1.11 to 2.61). These exploratory comparisons account for release date only. Genre, popularity, classification quality and shared franchises remain potential influences.

[Regression values](output/analysis/mode_trends.csv) · [Figure PDF](output/analysis/mode_trends.pdf) · [Changes per decade in CSV](output/analysis/decade_changes.csv) · [LaTeX table](output/analysis/decade_changes.tex)

## Overall ratings and the 2006 comparison

Across the 5,827 paired records, a one-point higher player rating corresponds to a 10.64-point higher Metacritic score on average (95% HC3 interval 10.19 to 11.10, R² = 0.3394). See the [rating regression](rating_regression.R) and [release cohorts](paper_figures/cohorts.csv).

The [piecewise models](mode_piecewise.R) allow slopes to change on 1 January 2006. The [signed gap](paper_figures/mode_piecewise_2006.csv) declines more slowly for singleplayer games after the cutoff when the lines meet (p = 0.006). Allowing a jump makes this slope change uncertain (p = 0.827). Neither mode shows a clear change in the [absolute gap](paper_figures/mode_piecewise_2006_absolute.csv) slope. Only 50 multiplayer games precede 2006. These exploratory comparisons cannot isolate the effects of a platform launch.

## What changed across release cohorts?

In the 5,823 dated records with both scores, the fitted player-minus-critic gap falls by **2.75 points per decade** (95% HC3 interval −3.19 to −2.31). Players tend to score newer releases lower relative to critics. The **absolute difference falls by 1.09 points per decade** (−1.39 to −0.80). The ratings move closer on average by this measure. The sign of a difference and its size answer distinct questions.

The linear trends are small compared with game-to-game variation. Release date explains 2.60% of the signed gap and 0.88% of the absolute gap. For the signed model the Pearson correlation is −0.161, Spearman correlation is −0.126, and residual standard deviation is 10.54 points. The slope is precisely estimated under the model's assumptions (HC3 p ≈ 5.05 × 10⁻³⁴). A precise estimate can still explain very little.

[Compare the thresholds](output/analysis/thresholds.pdf) · [Signed difference](output/analysis/df/gap_by_days.pdf) · [Absolute difference](output/analysis/df/absolute_gap_by_days.pdf) · [Series size](output/analysis/df/gap_by_game_series_count.pdf)

| Minimum player ratings | Dated games | Signed change per decade | Absolute change per decade | Games with series data | Signed change per additional series game |
|---|---:|---:|---:|---:|---:|
| None | 5,823 | −2.75 | −1.09 | 2,823 | +0.018 |
| 5 | 5,821 | −2.74 | −1.09 | 2,822 | +0.016 |
| 10 | 5,315 | −2.67 | −1.00 | 2,615 | +0.020 |
| 30 | 3,939 | −2.08 | −1.02 | 2,134 | +0.033 |
| 50 | 3,255 | −1.93 | −0.92 | 1,866 | +0.024 |
| 100 | 2,287 | −1.60 | −0.85 | 1,416 | +0.027 |

The signed trend weakens at higher popularity thresholds. These nested samples reuse games and give sensitivity checks. The series slope's interval includes zero in every sample. For the base sample it runs from −0.019 to +0.055 points per additional game (R² = 0.0004). Missing series counts affect 3,004 paired records. A missing count cannot establish that a game is a standalone release, and the source field need not reflect series size at release.

The cross-section offers no direct evidence about the same game's reception changing with age. Selection into the reviewed sample, retrospective ratings of older games, reissues, franchise clustering and changing genre mix could affect the trends. HC3 allows unequal residual variance but assumes independent games. These are unadjusted associations. The results do not establish that critics themselves changed their standards.

## Reproduce the samples

Tested on Windows with Python 3.14. Run from the project directory in PowerShell.

~~~powershell
py -3.14 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m data_cleaning.cleaning
.\.venv\Scripts\python.exe -m unittest -v
~~~

The full source CSV, `data_cleaning/videogames_data.csv`, contains 899,585 records and all 54 columns (1.98 GB). Its size makes it impractical to include in Git. When the file is absent, [the cleaning script](data_cleaning/cleaning.py) downloads the pinned upstream Parquet file into temporary storage, converts it in batches and verifies every field before keeping only the CSV. The upstream SHA-256 is 9fe0024da52dac800ff0587b8bf7432388892c63cb99d041967afba53be1ee60. Descriptions contain embedded line breaks, so use a CSV reader to count records. For an existing sample, use `pd.read_csv("output/df_1.csv", parse_dates=["released"])`.

Without the source CSV, the export tests are skipped. The tests check threshold boundaries on synthetic records and compare all eight exported tables against the original IDs, counts and scores. Run them after generating the tables. To run only the synthetic tests, use `.\.venv\Scripts\python.exe -m unittest -v data_cleaning.test_cleaning.CleaningTests`.

## Inclusion rules

The [cleaning script](data_cleaning/cleaning.py) uses the presence of both scores as the only requirement for the base sample. It partitions all 899,585 source rows into three mutually exclusive tables. A missing rating count does not disqualify a game with both scores.

| Step | Excluded at this step | Remaining |
|---|---:|---:|
| Source CSV | 0 | 899,585 |
| Require a Metacritic score | 892,455 | 7,130 |
| Require a player score | 1,303 | 5,827 |
| Require a valid release date for time trends only | 4 | 5,823 |

- [Missing Metacritic](output/missing_metacritic.csv.gz) includes 879,606 games missing both scores and 12,849 with only a player score. The repository stores this large CSV in gzip format. Running the cleaner also writes an uncompressed local copy.
- [Missing player rating](output/missing_player_rating.csv) includes only the 1,303 games with a critic score but no player score.
- [Paired sample](output/df.csv) contains the 5,827 remaining records (0.648% of the source). Limited score coverage restricts how well the results generalize to the full dataset.

The five additional samples apply player rating count thresholds only after selecting the paired sample. The base row in the [decade table](paper_figures/decade_changes.csv) records its unrestricted minimum as `NA`. The source field `platforms` becomes `platform`. Missing or invalid dates are left blank in the exported CSVs.

| Table | Minimum player ratings | Games | With release date | Historical |
|---|---:|---:|---:|---:|
| df | None | 5,827 | 5,823 | 46 |
| df_1 | 5 | 5,825 | 5,821 | 46 |
| df_2 | 10 | 5,318 | 5,315 | 46 |
| df_3 | 30 | 3,940 | 3,939 | 45 |
| df_4 | 50 | 3,255 | 3,255 | 45 |
| df_5 | 100 | 2,287 | 2,287 | 45 |

### Examples of score exclusions and the five-rating sensitivity check

The first six examples below lack one or both scores and never enter the paired sample. Of the 5,827 paired games, only the last two fall below the five-rating cutoff. Both remain in the base analysis.

These examples illustrate different exclusion reasons in the [source snapshot](https://huggingface.co/datasets/atalaydenknalbant/video-games-dataset/tree/d9f5c486875b6309255b5fb10709480ace0eede7). A dash means the value was missing. Titles and IDs follow the source.

| RAWG ID | Title | Ratings | Player score | Metacritic |
|---:|---|---:|---:|---:|
| 622113 | Contested Skies | — | — | — |
| 407559 | Soulcalibur (1998) | — | — | 98 |
| 47638 | Airport Scanner | — | — | 74 |
| 29145 | Game Party In Motion | 1 | — | — |
| 30202 | Sid Meier's Gettysburg! | 2 | — | 92 |
| 395977 | NieR:Automata BECOME AS GODS Edition | 2 | — | 90 |
| 24942 | SpongeBob SquarePants: The Yellow Avenger | 4 | 3.83 | 67 |
| 438612 | Dragon Ball Z: Shin Budokai | 4 | 4.17 | 70 |

Selection applies to individual RAWG records. The excluded *Soulcalibur (1998)* record lacks a player score. The retained *Soulcalibur* record (ID 54751, 84 ratings) shares its release date and Metacritic score.

## Decisions to revisit in the paper

- **Malicious review bombing.** This dataset provides aggregate scores and counts without individual rating histories or timestamps. We cannot reliably distinguish coordinated attempts to manipulate scores from genuine player dissatisfaction, so we cannot adjust for malicious review bombing or estimate how much it affects the player–critic gap.

- The signed gap is rating_review_difference = 20 × rating − metacritic. Positive values favor the player score. This assumes equal fractions of the maximum are comparable. Opposite gaps can cancel in a mean. Compare absolute gaps and within-cohort rank correlations as sensitivity checks.
- The base analysis uses `rating` and `metacritic`. Only the sensitivity samples use `ratings_count` for selection. We do not use `reviews_count` as a proxy for the number of professional critics.
- Inspect missing score rates by release year. The two exclusion tables are disjoint, while the five threshold samples overlap.

- During the author's first audit, five borderline games were promoted to historical by judgment. These were Counter-Strike: Global Offensive (4291), Dota 2 (10213), Hollow Knight (9767), Overwatch (22508) and Baldur's Gate III (324997). Revisit their inclusion and compare results with the original classification. Of 58 historical titles, 12 lack Metacritic scores.
- [historical_audit.csv](data_cleaning/historical_audit.csv) is a provisional judgment by RAWG ID. Change decision to historical, borderline or exclude and rerun. Only historical maps to True. Unlisted games default to False. Review exact editions, especially the two Civilization records.
- Selection favors lasting influence on genres, game design or player communities. References include [The Strong's Hall of Fame](https://www.museumofplay.org/exhibits/world-video-game-hall-of-fame/) and [The Game Awards archive](https://thegameawards.com/rewind). This is a curated shortlist. Recent releases have had less time to demonstrate influence, and awards can reflect critical reception. Treat this flag as exploratory and check results without it.

## Primary gameplay experience

Every table includes primary_mode. The target is how players generally think of the game. This is an estimate based on researcher judgments and metadata. We have no representative survey of player perceptions.

- singleplayer covers games known mainly for solo play, including Elden Ring despite optional online interaction.
- multiplayer covers games known mainly for competition or group play, including most Call of Duty releases despite their campaigns.
- both/other includes games with multiple defining modes, paired experiences such as It Takes Two and cases with too little evidence to choose.

The classifier in [gameplay.py](data_cleaning/gameplay.py) applies ID decisions from [mode_decisions.csv](data_cleaning/mode_decisions.csv) first, then title and series rules, then tags and genre estimates. The classifier does not use player scores, critic scores or the gap. Classify before splitting the samples so each game has a consistent label. Add or revise decisions by RAWG ID and rerun the cleaning module and tests.

Use output/mode_audit.csv to review the basis of each assignment. In df, 1,510 decisions used titles, series or individual IDs. The remaining 4,317 used metadata or a fallback. Of the 1,799 both/other games, 1,056 had mixed metadata and 346 had insufficient evidence or an uncertain genre. Treat these separately from established hybrids when checking robustness. Tag completeness can vary by release year. Check the results excluding weak assignments and review ambiguous cases before treating mode as an explanatory variable.

Edition checks include [EA's cooperative pair games](https://www.ea.com/games/it-takes-two/it-takes-two/features), [Modern Warfare 2 Campaign Remastered](https://blog.activision.com/call-of-duty/2020-03/Call-of-Duty-Modern-Warfare-2-Campaign-Remastered-Returns) and [Elden Ring Nightreign](https://en.bandainamcoent.eu/elden-ring/elden-ring-nightreign). These sources describe the modes available. The primary identity remains a judgment.

## Category comparisons in the base sample

The bars show group medians, with vertical lines from the first to third quartile. A group with a negative median has a lower player score than critic score at the median of **game-level differences**. The independently computed difference between two group medians could differ.

- [Mode](output/analysis/df/gap_by_mode.pdf) — singleplayer −2.0 (3,548), both/other −3.6 (1,799), multiplayer −5.6 (480). Their middle halves overlap substantially. The respective IQRs are 11.2, 13.2 and 12.05 points. All three show one prominent estimated density peak. Tukey's rule flags 155, 54 and 16 observations respectively. The largest empty intervals are 10.0, 13.2 and 3.8 points, all in the tails.
- [Genre](output/analysis/df/gap_by_genre.pdf) — massively multiplayer −8.4 (127), sports −6.1 (300), adventure −2.0 (2,122). Mode and genre share some of the same classification evidence.
- [Tags](output/analysis/df/gap_by_tag_overview.pdf) — among 61 tags with at least 200 games, PvP has a median of −8.2 (202) and true exclusive +0.4 (455). Of 1,644 included tags, 1,303 have fewer than 20 games. Extreme ranks from many overlapping comparisons are exploratory.
- [ESRB](output/analysis/df/gap_by_esrb.pdf) — Mature −0.8 (1,141), Teen −2.2 (1,379) and Everyone 10+ −3.2 (670). There are 1,948 missing ESRB entries. Rating Pending is a separate observed label with only six games.
- [Platforms](output/analysis/df/gap_by_platform_overview.pdf) — platforms share game-level scores. Differences describe the mix of titles credited to a platform. A game available on PC and PlayStation contributes the same gap to both.
- [Studio](output/analysis/df/gap_by_studio.pdf) — Nintendo −1.3 (188), Xbox −1.6 (297), PlayStation −2.8 (218), Valve −6.8 (23), Indie −5.4 (1,317). Family mappings span eras and include development partners. Genre-based assignment makes part of the indie comparison dependent on the genre analysis.
Developer region was excluded because we could not assign a region to 2,491 of 5,827 paired records (42.7%). Missing locations could differ systematically by type of game or release year.

**Cases worth checking.** The Corporate Machine has a −60.0 gap and Crime Life: Gang Wars +54.6. Earthworm Jim 2 has the highest Cook's distance in the signed date model. Sonic Adventure and Sonic Chronicles: The Dark Brotherhood both have a series count of 62 but gaps of +31.0 and −30.4. The pipeline keeps flagged games. An extreme value alone does not demonstrate a data error or review bombing.

## Games with incomplete scores

The count outcome is the number of player ratings. Only observed scores enter score models. Every slope below uses dated games and is expressed per ten years of release date.

| Missing field | Outcome | Dated n | Slope per decade | R² |
|---|---|---:|---:|---:|
| Metacritic | Rating count | 56,065 | −2.01 | 0.0030 |
| Metacritic | Player score × 20 | 12,448 | −2.63 | 0.0275 |
| Player rating | Rating count | 1,041 | +0.095 | 0.0020 |
| Player rating | Critic score | 1,286 | +0.124 | <0.0001 |

Among the 892,455 games [missing Metacritic](output/missing_metacritic.csv.gz), 12,849 have a player score and 59,526 have a recorded player rating count. Those are separate outcomes. Among dated games with a recorded count, nine predate Pong and 25 dates fall after the dataset card's June 28, 2026 update. Release dates can be projections. Count distributions are strongly right-skewed and newer games have less exposure time.

Of the 1,303 games [missing only the player score](output/missing_player_rating.csv), 251 also lack a rating count. These games remain eligible for the critic score regression if dated. The 1,052 observed counts range from one to five. The Indie proxy covers 251 of the 1,303 games and 588 have unmapped credits. The available labels cannot establish that most excluded games are indie.

## Why some dates come before Pong

November 29, 1972 is day zero for the regression. Earlier dates have negative values. Moving day zero changes the intercept of a straight line but leaves the slope and fitted values unchanged.

The nine pre-Pong records with positive player rating counts all belong to missing_metacritic.csv. The source lists Tennis for Two (1958), Spacewar! (1962), ZeusOfTheCrows (1970), Empire, Star Trek, Galaxy Game, Computer Space and The Oregon Trail (1971), and Hunt the Wumpus (1972).

[Brookhaven National Laboratory](https://www.bnl.gov/about/history/firstvideo.php) documents Tennis for Two, and the [Computer History Museum](https://www.computerhistory.org/timeline/graphics-games/) documents games before Pong. Exact dates deserve separate scrutiny. The January 1, 1970 entry for ZeusOfTheCrows could be a placeholder, and the [historical account of Hunt the Wumpus](https://www.irt.org/foldoc/Hunt%20the%20Wumpus.htm) places its creation around 1973. We retained the recorded dates without claiming they were all verified.

As a sensitivity check, removing the nine records changes the missing-Metacritic rating-count slope from -2.007 to -2.012 per decade. Eight had a player score. Removing those changes the score slope from −2.627 to −2.655 points per decade. None of the nine contributes to a paired-score model.

## Computation and audit trail

Run from the repository root with the included samples or after rebuilding them. Use base R with Cairo support (tested with [R 4.6.2 for Windows](https://cran.r-project.org/bin/windows/base/)) and the Python environment described under [Reproduce the samples](#reproduce-the-samples). R reads the eight CSVs in output/ directly, extracts the ESRB name, fits the models, assigns categories, computes summaries and creates vector PDFs.

~~~powershell
$env:PYTHON = (Resolve-Path .\.venv\Scripts\python.exe).Path
Rscript --vanilla paper_figures/build.R
Rscript --vanilla analysis.R
& $env:PYTHON check_analysis.py
~~~

If Rscript is outside PATH, use its full path. The full results live under `output/analysis/`. [analysis.R](analysis.R) creates the exploratory results and [check_analysis.py](check_analysis.py) verifies them and packages a separate figures archive. The repository includes the main figures and summary tables. Run the analysis locally to regenerate all sample folders. Upload an individual PDF to Overleaf and use `\includegraphics[width=\linewidth]{gap_by_days.pdf}` with the graphicx package. Use the page option for multipage files. Each overview contains the 18 largest groups. Full PDFs retain every category.

- [regressions.csv](output/analysis/regressions.csv) includes slopes per day or series game, annualized date slopes, intercepts, HC3 95% intervals and two-sided p-values, Pearson and Spearman correlations, R², residual SD, eligible rows, exclusions and prediction errors. The intervals use the original x units. Multiply date coefficients and interval bounds by 3,652.5 for decades. The intercept may extrapolate outside the data. The paired release dates span 1980–2024.
- Each regression uses an unweighted least-squares line with an intercept. Dates are calendar days from 1972-11-29. Binning applies only to drawing points. The flags CSV reports externally studentized residuals above 3 in absolute value or Cook's distance above 4/n. The thresholds are screening rules.
- Five random folds with a fixed seed compare linear, logarithmic and offset exponential mean functions using RMSE on the original scale. Each model uses the same held-out games within a comparison. The log predictor is log(1 + x − min(0, minimum x)). For the exponential, fit a + b × (exp(k × t) − 1), with t scaled to the training range and 0.01 ≤ |k| ≤ 8. The offset permits signed gaps. A curve replaces the line only if it reduces held-out RMSE by more than 1%, an exploratory practical criterion. None cleared it. Other shapes or local changes remain possible.
- [coverage.csv](output/analysis/coverage.csv) separates unique games from group memberships. Missing values are dropped per analysis. Tags containing singleplayer or multiplayer, including spaced and hyphenated variants, are omitted. Within each field, duplicate memberships for the same game are collapsed. All thresholds use player rating counts alone.
- Group CSVs include sample SD about the mean, root mean squared distance from the median, unscaled median absolute deviation, quartiles, IQR, extrema, range, largest adjacent gap and its endpoints. The outlier CSV identifies games outside Q1 − 1.5 IQR or Q3 + 1.5 IQR. For groups with at least 20 observations, peak counts use R's default kernel density bandwidth and local maxima reaching 15% of the highest density. Constant groups have one peak. Modality is bandwidth-sensitive, especially for discrete counts. A detected peak need not represent a distinct population.
- [studio_rules.csv](studio_rules.csv) applies the first matching name pattern in each developer credit. Nintendo includes Monolith Soft and Intelligent Systems by design. These are research groupings, with no claim of legal ownership at release. Reference points include [Nintendo](https://www.nintendo.co.jp/jobs/affiliates/index.html), [PlayStation Studios](https://www.playstation.com/en-gb/corporate/playstation-studios/) and [Xbox Game Studios](https://news.xbox.com/en-us/2019/02/05/introducing-xbox-game-studios/). Each sample includes a developer_lookup.csv for auditing. Unmapped developers are eligible for the Indie proxy only when the game has an Indie genre and no mapped developer. Empty credits remain separate. A partial match contributes only the identified families. The mappings are provisional.
