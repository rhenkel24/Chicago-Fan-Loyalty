# Do Chicago Fans Show Up for Losing Teams?

ISA 401 Final Project, Fall 2026, Solo project (no team number assigned), Section A

Fan loyalty across the Cubs, White Sox, Bulls and Blackhawks: 2,744 home games, 2015–2026, built from scraped game logs, scraped stadium capacities and a weather API.

## Submission

| Item | Link |
|---|---|
| Dashboard (Power BI) | [Open the report](https://app.powerbi.com/links/aAKBZwhsTJ?ctid=4605e262-b447-4aaa-aea7-f70112a6dda8&pbi_source=linkShare) (Miami University login required; Miami does not allow public Publish to web) |
| Recorded technical presentation (YouTube, unlisted) | https://youtu.be/JV8MSz06fdM |
| This repository | https://github.com/rhenkel24/chicago-fan-loyalty |

## Team

| Member | What I built | Portfolio project entry |
|---|---|---|
| Reagan Henkel | Solo project: all three acquisition pipelines (Sports-Reference and Wikipedia scrapers, Open-Meteo API), cleaning, merge, validation, and the Power BI report | https://rhenkel24.github.io/portfolio/#chicago-fan-loyalty |

## The Question

**When a Chicago team loses, do its fans stop coming, and which fanbase is the most loyal?**

Ticket, concession and sponsorship revenue all depend on attendance. If attendance barely moves when a team loses, the team has a loyal brand and pricing power; if it collapses, the team needs promotions, dynamic pricing or a faster rebuild. Chicago is a natural test: four major teams, indoor and outdoor, two baseball clubs splitting one market, and plenty of losing (the White Sox lost 121 games in 2024). No single existing dataset has game-level attendance, stadium capacity and game-day weather together, so the dataset had to be built from scratch.

## Data Sources

Three sources, two methods (web scraping and API).

| Source | Link | Method | One row is | Code |
|---|---|---|---|---|
| Sports-Reference game logs (Baseball-, Basketball-, Hockey-Reference) | [baseball-reference.com](https://www.baseball-reference.com), [basketball-reference.com](https://www.basketball-reference.com), [hockey-reference.com](https://www.hockey-reference.com) | Web scraping (`httr2`, `rvest`) | one game in a team's season schedule | `markdowns/01_acquire.Rmd` |
| Wikipedia stadium infoboxes (Wrigley Field, Rate Field, United Center) | [en.wikipedia.org](https://en.wikipedia.org/wiki/United_Center) | Web scraping (`rvest`) | one stadium | `markdowns/01_acquire.Rmd` |
| Open-Meteo Historical Weather API | [open-meteo.com](https://open-meteo.com/en/docs/historical-weather-api) | REST API (`httr2`, JSON) | one stadium on one day | `markdowns/01_acquire.Rmd` |

Coverage: MLB 2015–2026; NBA and NHL 2015-16 through the current 2026-27 season (games played through early December 2026). Re-running the pipeline pulls the latest games.

## Pipeline

| Step | File | What it does |
|---|---|---|
| 1. Acquire | `markdowns/01_acquire.Rmd` | Builds 48 Sports-Reference URLs (4 teams × 12 seasons), downloads them politely (4 s between requests, cached), parses each table by its `data-stat` attributes; scrapes 3 Wikipedia infoboxes; calls the weather API once per stadium. Writes `data/raw/`. |
| 2. Clean and transform | `markdowns/02_clean.Rmd` | Maps three sites' column names to one schema, parses dates, numbers and doubleheaders, computes pre-game winning %, keeps played home games (logging every removal), adds day/night, weekend, rivalry and COVID flags; extracts capacity numbers with regex; tidies weather. |
| 3. Merge | `markdowns/03_merge.Rmd` | Joins games → capacity (venue + league) and → weather (venue + date), checks row counts and unmatched rows, computes % of capacity, builds the team-season and fan-loyalty tables. |
| 4. Validate and summarize | `markdowns/04_validate.Rmd` | 12-rule validation table, summary statistics, missingness, exploratory charts. |

Shared settings (teams, seasons, stadium coordinates, rivalries) and helper functions are in `R/helpers.R`. Raw files go in `data/raw/`; the cleaned and merged files go in `data/processed/`.

## Dashboard (Power BI)

The published report is [here](https://app.powerbi.com/links/aAKBZwhsTJ?ctid=4605e262-b447-4aaa-aea7-f70112a6dda8&pbi_source=linkShare) (Miami login required). The Power BI report source is in `powerbi/` as a Power BI Project (`ChicagoFanLoyalty.pbip`). It reads the three final CSVs straight from this repository's `data/processed/` folder, so it always shows the latest pipeline output. To open it: Power BI Desktop → File → Open → `powerbi/ChicagoFanLoyalty.pbip`, then Home → Refresh (choose **Anonymous** if asked how to connect to the web source).

Pages: overview · winning vs crowds · loyalty ranking · attendance over time · Bulls spotlight · winning vs losing record · day of week · rivalry games · weather · takeaways.

## How to Reproduce

1. R version: 4.3 or newer. Packages: rvest, httr2, dplyr, tidyr, readr, stringr, lubridate, purrr, tibble, ggplot2, jsonlite, rmarkdown, knitr, scales, rlang (`run_all.R` installs any that are missing).
2. API keys: **none needed**. Open-Meteo does not use a key, so no `.Renviron` is required (it stays in `.gitignore` in case one is added).
3. Open `project.Rproj` and run `source("run_all.R")`, or knit the four files in `markdowns/` in order, 01 to 04. The first run takes about 4 minutes because of the scraping delay; pages are cached in `data/raw/cache/` (git-ignored), so later runs are fast. Delete that folder to pull fresh data.

## The Final Dataset

- File: `data/processed/chicago_home_games.csv`
- One row is: one Chicago home, regular-season game that has been played
- Rows and columns: 2,744 rows × 31 columns (2,533 used in the analysis after COVID and missing-attendance exclusions)
- Companion files: `chicago_team_seasons.csv` (one row per team-season), `chicago_fan_loyalty.csv` (one row per team)

| Column | Type | Description | Source |
|---|---|---|---|
| `game_id` | text | Team_date_game# (unique key; game # separates doubleheaders) | derived |
| `team`, `league`, `venue` | text | Team, MLB/NBA/NHL, home stadium | Sports-Reference / helpers |
| `season`, `season_label`, `season_status` | int / text | Season (NBA/NHL = year it ends), display label, Complete or In progress | Sports-Reference |
| `game_date`, `dh_game` | date / int | Game date and doubleheader game number | Sports-Reference |
| `day_of_week`, `weekend`, `month` | text / logical | Calendar context (weekend = Fri–Sun) | derived |
| `day_night` | text | Day or Night (MLB from D/N column, NBA from start time; NA for NHL) | Sports-Reference |
| `opponent`, `rivalry` | text / logical | Opponent; TRUE for Cubs–Cardinals, Cubs–Sox, Bulls–Pistons, Hawks–Red Wings/Blues | Sports-Reference / helpers |
| `result`, `win`, `team_score`, `opp_score` | text / logical / num | Outcome and score | Sports-Reference |
| `pre_game_win_pct` | num | Team's winning % in all games played before this one | derived |
| `season_win_pct` | num | Team's winning % for the season (to date if in progress) | derived |
| `attendance` | num | Reported attendance | Sports-Reference |
| `capacity` | num | Listed seating capacity | Wikipedia |
| `capacity_pct` | num | attendance ÷ capacity | derived |
| `temp_max_f`, `temp_min_f`, `precip_in`, `snow_in`, `wind_max_mph` | num | Weather at the stadium that day | Open-Meteo API |
| `covid_era` | logical | TRUE if crowds were banned or restricted | derived |
| `include_in_analysis` | logical | FALSE for COVID-era games and missing attendance | derived |

## Data Issues and How We Handled Them

| Issue | What I did |
|---|---|
| Three sites name columns differently (`pts` / `R` / `goals`) | Read each cell by Sports-Reference's `data-stat` attribute and mapped to one schema; the code stops if any field comes back empty for a whole league |
| Header rows repeat inside long tables; some tables sit inside HTML comments | Dropped `thead` rows; stripped comment markers before parsing |
| Baseball dates have no year ("Thursday, Mar 28 (1)") | Added the season year; `(1)`/`(2)` became `dh_game` so doubleheaders keep unique keys |
| Attendance stored as text with commas | Parsed to numbers; blanks became `NA` |
| Away, neutral-site and not-yet-played games (5,594 rows scraped) | Removed 2,794 away and 56 unplayed games (0 neutral, 0 duplicates); counts in `data/processed/cleaning_log.csv` |
| Attendance not comparable across stadiums | Converted to % of listed capacity (Wrigley 41,649; Rate Field 40,615; United Center 20,917 basketball / 19,717 hockey) |
| COVID seasons | Flagged 194 games (`covid_era`), kept them, excluded from analysis |
| 16 non-COVID White Sox games with no attendance (mostly the second game of doubleheaders) | Kept, excluded from analysis |
| Reported attendance above listed capacity | Kept: teams report tickets distributed, including standing room |
| Weather archive lags about a week | The 3 most recent games have no weather; flagged |

## Validation Table

Full row-level table: `data/processed/validation_table.csv`. Summary: `data/processed/validation_summary.csv`.

| Rule | Rows that break it | What we did |
|---|---|---|
| Missing attendance | 140 | Kept; excluded from analysis (124 are COVID-era) |
| Attendance zero or negative | 0 | — |
| Attendance above listed capacity | 491 | Kept: 243 Blackhawks, 232 Bulls, 16 Cubs games (teams count standing room) |
| Attendance below 20% of capacity (non-COVID) | 1 | Kept; a single August 2021 White Sox game |
| Failed join: no capacity | 0 | — |
| Failed join: no weather | 3 | Kept; games in the past week, before the API archive catches up |
| Impossible temperature | 0 | — |
| Invalid result | 0 | — |
| Missing or negative score | 0 | — |
| Game date outside its season window | 0 | — |
| Duplicate `game_id` | 0 | — |
| COVID-era game | 194 | Kept; excluded from analysis |

## Limitations

- Reported attendance is tickets sold or distributed, not people in seats, so no-shows are invisible.
- Capacity is the current Wikipedia figure for every season; Wrigley's capacity changed slightly during its 2015–19 renovation.
- The Bears are excluded: about 8 home games a year and near-constant sellouts leave almost no variation.
- Hockey-Reference gives no start time, so NHL games have no day/night value.
- About 10 complete seasons per team: the loyalty measure is descriptive, not causal (roster stars, opponent quality and pricing also matter).

## Use of AI Tools

AI assistance (Claude) was used to help write the R code and documentation. I ran the pipeline, checked sample games against the source websites, and am responsible for the results.
