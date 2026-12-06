# =============================================================================
# helpers.R — shared settings and functions used by every .Rmd in the pipeline
# Project: Do Chicago Fans Show Up for Losing Teams?
# =============================================================================

suppressPackageStartupMessages({
  library(tibble)
  library(rvest)
  library(httr2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(lubridate)
  library(purrr)
  library(ggplot2)
  library(jsonlite)
})

# ---- Paths --------------------------------------------------------------------
# The .Rmd files live in markdowns/ and knit from there; run_all.R runs from the
# project root. ROOT points at the project folder either way.
ROOT <- if (basename(getwd()) == "markdowns") ".." else "."
pp <- function(...) file.path(ROOT, ...)

# ---- Project settings -------------------------------------------------------

# MLB seasons are a single calendar year. NBA/NHL seasons are labelled by the
# year they END (2025 = the 2024-25 season), which is how Sports-Reference
# names its pages. The last value is the season in progress right now.
MLB_SEASONS     <- 2015:2026
WINTER_SEASONS  <- 2016:2027

# One row per team we study.
TEAMS <- tribble(
  ~team,                ~league, ~site,                                   ~sr_code, ~table_id,       ~venue,
  "Chicago Cubs",       "MLB",   "https://www.baseball-reference.com",    "CHC",    "team_schedule", "Wrigley Field",
  "Chicago White Sox",  "MLB",   "https://www.baseball-reference.com",    "CHW",    "team_schedule", "Rate Field",
  "Chicago Bulls",      "NBA",   "https://www.basketball-reference.com",  "CHI",    "games",         "United Center",
  "Chicago Blackhawks", "NHL",   "https://www.hockey-reference.com",      "CHI",    "games",         "United Center"
)

# Stadium coordinates (used for the weather API) and Wikipedia pages
# (used to scrape listed seating capacity).
VENUES <- tribble(
  ~venue,          ~latitude, ~longitude, ~wiki_url,
  "Wrigley Field", 41.9484,   -87.6553,   "https://en.wikipedia.org/wiki/Wrigley_Field",
  "Rate Field",    41.8299,   -87.6338,   "https://en.wikipedia.org/wiki/Rate_Field",
  "United Center", 41.8807,   -87.6742,   "https://en.wikipedia.org/wiki/United_Center"
)

# Rivalry games (documented assumption — edit if you disagree).
RIVALS <- tribble(
  ~team,                ~opponent_pattern,
  "Chicago Cubs",       "^(STL|CHW)$",
  "Chicago White Sox",  "^(CHC)$",
  "Chicago Bulls",      "Detroit Pistons",
  "Chicago Blackhawks", "Detroit Red Wings|St\\. Louis Blues"
)

USER_AGENT <- "ISA401 student project (Miami University) - educational use"

# ---- Polite web fetching with a local cache ---------------------------------
# Every page is saved to data/raw/ the first time it is downloaded. Re-running
# the pipeline reads the saved copy instead of hitting the website again.
# Sports-Reference asks scrapers to stay under 20 requests per minute, so we
# wait 4 seconds between live requests.

fetch_cached <- function(url, path, pause = 4) {
  if (file.exists(path) && file.size(path) > 0) return(path)
  message("Downloading: ", url)
  resp <- request(url) |>
    req_user_agent(USER_AGENT) |>
    req_retry(max_tries = 3, backoff = ~ 10) |>
    req_error(is_error = function(resp) FALSE) |>
    req_perform()
  Sys.sleep(pause)
  if (resp_status(resp) != 200) {
    warning("Got HTTP ", resp_status(resp), " for ", url, " - skipping.")
    return(NA_character_)
  }
  writeBin(resp_body_raw(resp), path)
  path
}

# ---- Sports-Reference table parser ------------------------------------------
# Sports-Reference tags every cell with a `data-stat` attribute (e.g.
# data-stat="attendance"). Reading cells by that attribute is much sturdier
# than relying on column positions, which change when the site is redesigned.
# Some tables are hidden inside HTML comments, so we strip comment markers first.

parse_sr_table <- function(html_path, table_id) {
  raw <- read_file(html_path)
  raw <- gsub("<!--|-->", "", raw)
  doc <- read_html(raw)
  tbl <- html_element(doc, paste0("table#", table_id))
  if (inherits(tbl, "xml_missing")) {
    warning("Table #", table_id, " not found in ", html_path)
    return(NULL)
  }

  # Header labels, so a column can be found by its visible name if needed.
  head_cells <- html_elements(tbl, "thead tr:last-child th")
  labels <- setNames(html_text2(head_cells), html_attr(head_cells, "data-stat"))

  rows <- html_elements(tbl, "tbody tr")
  row_class <- html_attr(rows, "class")
  rows <- rows[is.na(row_class) | !str_detect(row_class, "thead|spacer|over_header")]

  out <- map_dfr(rows, function(r) {
    cells <- html_elements(r, "th, td")
    vals  <- html_text2(cells)
    names(vals) <- html_attr(cells, "data-stat")
    vals <- vals[!is.na(names(vals)) & names(vals) != "" & !duplicated(names(vals))]
    as_tibble_row(as.list(vals))
  })
  attr(out, "labels") <- labels
  out
}

# Return the first column that exists, trying data-stat names first and then
# the visible header label. Returns NA if nothing matches.
pick_col <- function(df, stats, label_regex = NULL) {
  hit <- intersect(stats, names(df))
  if (length(hit) > 0) return(df[[hit[1]]])
  labels <- attr(df, "labels")
  if (!is.null(label_regex) && !is.null(labels)) {
    stat <- names(labels)[str_detect(labels, label_regex)]
    stat <- intersect(stat, names(df))
    if (length(stat) > 0) return(df[[stat[1]]])
  }
  rep(NA_character_, nrow(df))
}

# Turn "Thursday, Mar 28 (1)" or "Wed, Oct 23, 2024" or "2024-10-08" into a Date.
parse_sr_date <- function(x, season_year) {
  x <- str_squish(str_remove(x, "\\s*\\(\\d\\)"))
  x <- str_remove(x, "^[A-Za-z]+,\\s*")              # drop weekday
  no_year <- !is.na(x) & !str_detect(x, "\\d{4}")    # baseball pages omit the year
  x[no_year] <- paste(x[no_year], season_year[no_year])
  suppressWarnings(as.Date(parse_date_time(x, orders = c("Ymd", "bdY", "mdY"), quiet = TRUE)))
}

parse_number <- function(x) suppressWarnings(readr::parse_number(as.character(x)))

# Make sure output folders exist (git doesn't keep empty folders).
for (d in c("data/raw/cache/html", "data/raw/cache/weather", "data/processed")) {
  dir.create(pp(d), recursive = TRUE, showWarnings = FALSE)
}
