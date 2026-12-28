# Builds the Shinylive load-time test into _site/.
# Each app gets its own copy of the Shinylive files, so that a browser
# cannot use files from the other app in its cache. Each first load is
# then a real first load.
#
# Usage, from the root of the repository:
#   Rscript spikes/shinylive-load/build.R

spike <- file.path("spikes", "shinylive-load")
site <- "_site"
unlink(site, recursive = TRUE)
dir.create(site)

# In GitHub Actions, show each error as an annotation on the run. Anyone can
# read annotations of a public repository without a sign-in.
report <- function(e) {
  if (nzchar(Sys.getenv("GITHUB_ACTIONS"))) {
    msg <- gsub("[\r\n]+", " ", conditionMessage(e))
    cat("::error title=Shinylive export::", msg, "\n", sep = "")
  }
}

withCallingHandlers({
  for (app in c("lean", "full")) {
    shinylive::export(file.path(spike, app), file.path(site, app))
  }
}, error = report)

writeLines(c(
  "<!DOCTYPE html>",
  "<html lang=\"en\">",
  "<head>",
  "<meta charset=\"utf-8\">",
  "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
  "<title>Shinylive load-time test</title>",
  "</head>",
  "<body>",
  "<main>",
  "<h1>Shinylive load-time test</h1>",
  "<p>This page is a test. The demo is not ready yet.</p>",
  "<p>The two apps that follow use the same synthetic data. They measure the time of the first load in a browser.</p>",
  "<ul>",
  "<li><a href=\"lean/\">Lean app</a>: shiny, bslib and base R graphics</li>",
  "<li><a href=\"full/\">Full app</a>: shiny, bslib, ggplot2 and leaflet</li>",
  "</ul>",
  "<p>Built by QDT with public data. Not affiliated with or endorsed by the U.S. Geological Survey.</p>",
  "</main>",
  "</body>",
  "</html>"
), file.path(site, "index.html"))
