# Builds the static site into _site/ from the files in data/.
#
#   Rscript site/build.R [data] [_site]
#
# Pages:
#   index.html         the overview: figures, the map and the driest gages
#   gages/index.html   all gages in a table
#   gage/<number>.html one page for each gage, with two charts
#   method/index.html  the method, and the comparison with the USGS values
#   accessibility/     the accessibility statement
#   data/              the data files for download
# The explorer (Shinylive) goes into explorer/ (see site/explorer.R).

suppressPackageStartupMessages({
  library(htmltools)
  library(jsonlite)
})

# In GitHub Actions, show an R error as an annotation on the run.
globalCallingHandlers(error = function(e) {
  if (nzchar(Sys.getenv("GITHUB_ACTIONS"))) {
    cat("::error title=Site build (R)::", gsub("[\r\n]+", " ", conditionMessage(e)), "\n", sep = "")
  }
})

args <- commandArgs(trailingOnly = TRUE)
data_dir <- if (length(args) >= 1) args[[1]] else "data"
site_dir <- if (length(args) >= 2) args[[2]] else "_site"

source("app/theme.R")
source("site/svg.R")
source("site/pages.R")

read <- function(path, ...) read.csv(path, colClasses = c(site_no = "character"), stringsAsFactors = FALSE, ...)
gages <- read(file.path(data_dir, "gages.csv"))
status <- read(file.path(data_dir, "site", "status.csv"))
conditions <- read(file.path(data_dir, "site", "conditions.csv"))
thresholds <- read(gzfile(file.path(data_dir, "thresholds.csv.gz")))
summary_cmp <- read(file.path(data_dir, "comparison", "summary.csv"))
annual <- fromJSON(file.path(data_dir, "annual.json"))
state <- fromJSON(file.path(data_dir, "map", "virginia.geojson"), simplifyVector = FALSE)
counties <- fromJSON(file.path(data_dir, "map", "counties.geojson"), simplifyVector = FALSE)

conditions$date <- as.Date(conditions$date)
gages$label <- gage_label(gages$name)
site <- merge(gages, status, by = "site_no", all.x = TRUE, sort = FALSE)
site$drought_class[is.na(site$drought_class)] <- "Not in drought"
site$rank <- match(site$drought_class, drought_classes$class)
site <- site[order(site$rank, site$pct_7day, site$label), ]

ctx <- list(
  gages = site,
  conditions = conditions,
  thresholds = thresholds,
  comparison = summary_cmp,
  annual = annual,
  state = state,
  counties = counties,
  newest = max(as.Date(status$date), na.rm = TRUE)
)

unlink(site_dir, recursive = TRUE)
dir.create(site_dir, recursive = TRUE)
assets <- write_assets(site_dir)

write_page(site_dir, "index.html", overview_page(ctx), site_name, assets, depth = 0, current = "overview")
write_page(site_dir, "gages/index.html", gages_page(ctx), "All gages", assets, depth = 1, current = "gages")
for (i in seq_len(nrow(site))) {
  g <- site[i, ]
  write_page(site_dir, sprintf("gage/%s.html", g$site_no), gage_page(ctx, g),
             g$label, assets, depth = 1, current = "gages")
}
write_page(site_dir, "method/index.html", method_page(ctx), "Method and proof", assets, depth = 1, current = "method")
write_page(site_dir, "accessibility/index.html", accessibility_page(ctx), "Accessibility", assets, depth = 1, current = "")

downloads <- file.path(site_dir, "data")
write_page(site_dir, "data/index.html", data_page(ctx), "Data files", assets, depth = 1, current = "")
invisible(file.copy(file.path(data_dir, c("gages.csv", "annual.json")), downloads))
invisible(file.copy(file.path(data_dir, "site", c("status.csv", "conditions.csv")), downloads))
invisible(file.copy(file.path(data_dir, "thresholds.csv.gz"), downloads))
invisible(file.copy(file.path(data_dir, "comparison", c("summary.csv", "differences.csv")), downloads))
invisible(file.rename(file.path(downloads, "summary.csv"), file.path(downloads, "comparison_summary.csv")))
invisible(file.rename(file.path(downloads, "differences.csv"), file.path(downloads, "comparison_differences.csv")))

cat(sprintf("Site: %d pages in %s\n", nrow(site) + 5, site_dir))
