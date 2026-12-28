# Exports the explorer (app/explorer) with Shinylive into _site/explorer.
#
#   Rscript site/explorer.R [data] [_site]
#
# First it writes app/explorer/data.rds, a small copy of the data, and
# copies app/theme.R into the app folder.

args <- commandArgs(trailingOnly = TRUE)
data_dir <- if (length(args) >= 1) args[[1]] else "data"
site_dir <- if (length(args) >= 2) args[[2]] else "_site"
app_dir <- file.path("app", "explorer")

source("site/pages.R") # for gage_label()
read <- function(path) read.csv(path, colClasses = c(site_no = "character"), stringsAsFactors = FALSE)
gages <- read(file.path(data_dir, "gages.csv"))
status <- read(file.path(data_dir, "site", "status.csv"))
cond <- read(file.path(data_dir, "site", "conditions.csv"))
th <- read(gzfile(file.path(data_dir, "thresholds.csv.gz")))

gages$label <- gage_label(gages$name)
gages <- merge(gages[, c("site_no", "label")], status[, c("site_no", "pct_7day", "drought_class")], by = "site_no", all.x = TRUE)
gages <- gages[order(gages$label), ]
cond$date <- as.Date(cond$date)
cond <- cond[, c("site_no", "date", "value", "mean_7day", "pct_7day", "drought_class")]
th <- th[, c("site_no", "window", "month_day", "p10", "p25", "p50", "p75", "p90")]
for (k in c("p10", "p25", "p50", "p75", "p90")) th[[k]] <- signif(th[[k]], 4)

saveRDS(list(gages = gages, conditions = cond, thresholds = th), file.path(app_dir, "data.rds"), compress = "xz")
file.copy("app/theme.R", file.path(app_dir, "theme.R"), overwrite = TRUE)
cat(sprintf("Explorer data: %.1f MB\n", file.size(file.path(app_dir, "data.rds")) / 1e6))

report <- function(e) {
  if (nzchar(Sys.getenv("GITHUB_ACTIONS"))) {
    cat("::error title=Shinylive export::", gsub("[\r\n]+", " ", conditionMessage(e)), "\n", sep = "")
  }
}
withCallingHandlers(shinylive::export(app_dir, file.path(site_dir, "explorer")), error = report)

# WCAG 2.4.2: each page has a title that tells what it is. The Shinylive
# page has the title "Shiny App", so change it.
index <- file.path(site_dir, "explorer", "index.html")
html <- readLines(index, warn = FALSE, encoding = "UTF-8")
html <- sub("<title>Shiny App</title>", "<title>Explorer | Virginia Streamflow and Drought</title>", html, fixed = TRUE)
writeLines(html, index, useBytes = TRUE)
