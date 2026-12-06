# Runs the whole pipeline in order (open project.Rproj, then source("run_all.R")).
# Each notebook knits to an HTML report next to it in markdowns/.

needed <- c("rvest", "httr2", "dplyr", "tidyr", "readr", "stringr", "lubridate",
            "purrr", "tibble", "ggplot2", "jsonlite", "rmarkdown", "knitr", "scales", "rlang")
missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) install.packages(missing)

for (s in c("01_acquire.Rmd", "02_clean.Rmd", "03_merge.Rmd", "04_validate.Rmd")) {
  message("==== Knitting ", s, " ====")
  rmarkdown::render(file.path("markdowns", s), quiet = TRUE, envir = new.env())
}
message("Done. Final data is in data/processed/.")
