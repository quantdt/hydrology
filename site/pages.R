# Page layout and the content of each page. All text is written to the
# rules of ASD-STE100 Simplified Technical English (see STYLE.md).

notice <- "Built by QDT with public data. Not affiliated with or endorsed by the U.S. Geological Survey."
site_name <- "Virginia Streamflow and Drought"

# "S F SHENANDOAH RIVER AT FRONT ROYAL, VA" -> "South Fork Shenandoah River at Front Royal, VA"
gage_label <- function(name) {
  x <- toupper(name)
  # USGS abbreviations, expanded before the change to title case.
  long <- c(
    "\\bS F\\b" = "SOUTH FORK", "\\bN F\\b" = "NORTH FORK", "\\bE F\\b" = "EAST FORK",
    "\\bW F\\b" = "WEST FORK", "\\bM F\\b" = "MIDDLE FORK", "\\bS\\.? ?FK\\b" = "SOUTH FORK",
    "\\bN\\.? ?FK\\b" = "NORTH FORK", "\\bNR\\b" = "NEAR", "\\bBL\\b" = "BELOW", "\\bAB\\b" = "ABOVE",
    "\\bCR\\b" = "CREEK", "\\bBR\\b" = "BRANCH", "\\bTRIB\\b" = "TRIBUTARY", "\\bMTN\\b" = "MOUNTAIN",
    "\\bSTA\\b" = "STATION", "\\bRES\\b" = "RESERVOIR", "\\bLK\\b" = "LAKE", "\\bR\\b" = "RIVER",
    "\\bRIV\\b" = "RIVER", "\\bSPGS\\b" = "SPRINGS", "\\bRD\\b" = "ROAD", "\\bMT\\b" = "MOUNT",
    "\\bFT\\b" = "FORT", "\\bBRG\\b" = "BRIDGE", "\\bJCT\\b" = "JUNCTION"
  )
  for (pattern in names(long)) x <- gsub(pattern, long[[pattern]], x, perl = TRUE)
  x <- gsub("\\b([A-Z])([A-Z']*)", "\\1\\L\\2", x, perl = TRUE)
  small <- c("At", "Near", "Below", "Above", "Of", "And", "On", "In", "The", "To")
  for (w in small) x <- gsub(paste0("(?<=\\s)", w, "\\b"), tolower(w), x, perl = TRUE)
  gsub(",\\s*(Va|Md|Wv|Nc|Tn|Ky|Dc)\\b", ", \\U\\1", x, perl = TRUE)
}

write_assets <- function(site_dir) {
  out <- file.path(site_dir, "assets")
  dir.create(out, recursive = TRUE)
  font <- tryCatch(
    bslib::font_google("Public Sans", wght = c(400, 600, 700), local = TRUE),
    error = function(e) {
      message("Public Sans not available, so the site uses the system font: ", conditionMessage(e))
      NULL
    }
  )
  theme <- if (is.null(font)) qdt_theme() else qdt_theme(bslib::font_collection(font, "Segoe UI", "Arial", "sans-serif"))
  deps <- bslib::bs_theme_dependencies(theme)
  sheets <- character()
  for (dep in deps) {
    if (length(dep$stylesheet) == 0) next
    copied <- htmltools::copyDependencyToDir(dep, out, mustWork = TRUE)
    rel <- sub(paste0("^", normalizePath(site_dir, winslash = "/"), "/?"), "",
               normalizePath(copied$src$file, winslash = "/"))
    sheets <- c(sheets, file.path(rel, unlist(copied$stylesheet)))
  }
  file.copy("site/site.css", out)
  file.copy("site/site.js", out)
  c(sheets, "assets/site.css")
}

# A link to the explorer (a live demo) opens in a new browser tab, with hidden
# text for screen readers and an icon that shows the new tab (QDT design rule).
ext_icon <- function() {
  htmltools::HTML('<svg class="ext" viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false"><path d="M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/></svg>')
}
new_tab_link <- function(href, text, ...) {
  tags$a(href = href, target = "_blank", rel = "noopener", ..., text,
         tags$span(class = "visually-hidden", " (opens in a new tab)"), ext_icon())
}

nav_items <- list(
  overview = c("Overview", "index.html"),
  gages = c("All gages", "gages/index.html"),
  method = c("Method and proof", "method/index.html"),
  explorer = c("Explorer", "explorer/")
)

write_page <- function(site_dir, path, content, title, sheets, depth, current) {
  prefix <- strrep("../", depth)
  nav <- tags$nav(
    `aria-label` = "Main",
    tags$ul(class = "site-nav", lapply(names(nav_items), function(key) {
      item <- nav_items[[key]]
      if (key == "explorer") return(tags$li(new_tab_link(paste0(prefix, item[2]), item[1])))
      tags$li(tags$a(href = paste0(prefix, item[2]), `aria-current` = if (key == current) "page", item[1]))
    }))
  )
  # htmltools drops a <head> tag when it writes text, so the head is separate.
  head <- tagList(
    tags$meta(charset = "utf-8"),
    tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
    tags$title(if (title == site_name) site_name else paste(title, "|", site_name)),
    tags$meta(name = "description", content = "Streamflow percentiles and drought status at USGS stream gages in Virginia, updated each week."),
    lapply(sheets, function(s) tags$link(rel = "stylesheet", href = paste0(prefix, s)))
  )
  body <- tags$body(
      tags$a(class = "visually-hidden-focusable skip", href = "#main", "Skip to the main content"),
      tags$header(class = "site-header", div(
        class = "container-xl",
        tags$a(class = "brand", href = paste0(prefix, "index.html"), site_name),
        nav
      )),
      tags$main(id = "main", class = "container-xl", content),
      tags$footer(class = "site-footer", div(
        class = "container-xl",
        tags$p(class = "notice", notice),
        tags$p("The newest values are provisional. USGS can change them after a review."),
        tags$ul(
          class = "footer-links",
          tags$li(tags$a(href = paste0(prefix, "data/"), "Data files")),
          tags$li(tags$a(href = paste0(prefix, "accessibility/"), "Accessibility")),
          tags$li(tags$a(href = "https://www.quantdt.com", "Quantitative Data Technologies"))
        )
      )),
      tags$script(src = paste0(prefix, "assets/site.js"))
  )
  file <- file.path(site_dir, path)
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  writeLines(c("<!DOCTYPE html>", '<html lang="en">', "<head>", as.character(head), "</head>",
               as.character(body), "</html>"), file, useBytes = TRUE)
}

tile <- function(label, value, note, class = "") {
  div(class = paste("tile", class), div(class = "tile-label", label), div(class = "tile-value", value), div(class = "tile-note", note))
}

date_text <- function(d) format(as.Date(d), "%B %e, %Y") |> gsub(pattern = "  ", replacement = " ")

drought_legend <- function(gages) {
  counts <- table(factor(gages$drought_class, levels = drought_classes$class))
  tags$ul(class = "legend", lapply(seq_len(nrow(drought_classes)), function(i) {
    tags$li(legend_marker(drought_classes$shape[i], drought_classes$color[i]),
            sprintf("%s: %d", drought_classes$short[i], counts[[i]]))
  }))
}

pct_text <- function(p) ifelse(is.na(p), "No percentile", paste(ordinal(p), "percentile"))
pct_class <- function(p, cls) ifelse(is.na(p) | is.na(cls), pct_text(p), paste0(pct_text(p), ": ", cls))

# Counts of the comparison results, from annual.json.
cmp_counts <- function(annual) {
  cmp <- annual$comparison
  get <- function(k) if (is.null(cmp[[k]])) 0 else as.numeric(cmp[[k]])
  out <- list(same = get("same"), both = get("both-empty"), explained = get("explained"),
              different = get("different"), missing = get("missing"))
  out$total <- sum(unlist(out))
  out$compared <- out$total - out$missing
  out$agree <- out$same + out$both
  out
}

overview_page <- function(ctx) {
  g <- ctx$gages
  counts <- table(factor(g$drought_class, levels = drought_classes$class))
  in_drought <- sum(counts[1:3])
  cmp <- cmp_counts(ctx$annual)
  same_share <- 100 * cmp$agree / cmp$compared
  driest <- head(g[!is.na(g$pct_7day), ], 8)
  map_desc <- sprintf(
    "Map of Virginia with %d stream gages. %d gages are in drought, %d are below normal and %d are not in drought. The table on the All gages page gives the same data.",
    nrow(g), in_drought, counts[[4]], counts[[5]]
  )
  tagList(
    div(class = "page-head",
      tags$h1("Streamflow and drought in Virginia"),
      tags$p(class = "lead", sprintf(
        "Conditions on %s at %d USGS stream gages. Each gage has 30 years of daily data or more.",
        date_text(ctx$newest), nrow(g)
      ))
    ),
    div(class = "tiles",
      tile("In drought", in_drought, "The 7-day mean flow is below the 10th percentile for the day.", "tile-drought"),
      tile("Below normal", counts[[4]], "The 7-day mean flow is from the 10th to the 25th percentile."),
      tile("Not in drought", counts[[5]], "The 7-day mean flow is at the 25th percentile or higher."),
      tile("Same as USGS", sprintf("%.2f%%", same_share),
           sprintf("of %s percentile values that QDT can compare. A written rule explains each other value.", format(cmp$compared, big.mark = ",")),
           "tile-proof")
    ),
    div(class = "row g-4",
      div(class = "col-lg-8",
        tags$section(`aria-labelledby` = "map-h",
          tags$h2(id = "map-h", "Drought status at each gage"),
          drought_legend(g),
          drought_map(g, ctx$state, ctx$counties, "Drought status of the stream gages in Virginia", map_desc)
        )
      ),
      div(class = "col-lg-4",
        tags$section(`aria-labelledby` = "low-h",
          tags$h2(id = "low-h", "Lowest 7-day flows now"),
          tags$ol(class = "driest", lapply(seq_len(nrow(driest)), function(i) {
            d <- driest[i, ]
            tags$li(tags$a(href = sprintf("gage/%s.html", d$site_no), d$label),
                    tags$span(class = "meta", pct_class(d$pct_7day, d$drought_class)))
          })),
          tags$p(tags$a(href = "gages/index.html", sprintf("See all %d gages", nrow(g))))
        ),
        tags$section(class = "explorer-card", `aria-labelledby` = "exp-h",
          tags$h2(id = "exp-h", "Explorer"),
          tags$p("Compare the gages and the water years in an R Shiny app. The app runs R in your browser, so it needs approximately 30 seconds to start."),
          new_tab_link("explorer/", "Open the explorer", class = "btn btn-primary")
        )
      )
    )
  )
}

gages_page <- function(ctx) {
  g <- ctx$gages
  tagList(
    tags$nav(`aria-label` = "Breadcrumb", tags$ol(class = "breadcrumb",
      tags$li(class = "breadcrumb-item", tags$a(href = "../index.html", "Overview")),
      tags$li(class = "breadcrumb-item active", `aria-current` = "page", "All gages")
    )),
    div(class = "page-head",
      tags$h1("All gages"),
      tags$p(class = "lead", sprintf(
        "%d gages, from the driest. The data is for %s. Select a gage to see its charts.",
        nrow(g), date_text(ctx$newest)
      ))
    ),
    div(class = "table-responsive", tags$table(class = "table table-sm data",
      tags$caption(class = "visually-hidden", "Drought status and flow of each gage"),
      tags$thead(tags$tr(
        tags$th(scope = "col", "Gage"), tags$th(scope = "col", "County"), tags$th(scope = "col", "Date"),
        tags$th(scope = "col", class = "num", "7-day mean (ft³/s)"), tags$th(scope = "col", class = "num", "Percentile"),
        tags$th(scope = "col", "Drought status"), tags$th(scope = "col", "Daily flow class")
      )),
      tags$tbody(lapply(seq_len(nrow(g)), function(i) {
        d <- g[i, ]
        tags$tr(
          tags$th(scope = "row", tags$a(href = sprintf("../gage/%s.html", d$site_no), d$label)),
          tags$td(d$county), tags$td(ifelse(is.na(d$date), "No data", d$date)),
          tags$td(class = "num", num(d$mean_7day)), tags$td(class = "num", ifelse(is.na(d$pct_7day), "", ordinal(d$pct_7day))),
          tags$td(d$drought_class), tags$td(ifelse(is.na(d$flow_class), "", d$flow_class))
        )
      }))
    ))
  )
}

legend_bands <- function() {
  items <- list(
    c("much_below", "Below the 10th percentile"), c("below", "10th to 25th"),
    c("normal", "25th to 75th"), c("above", "75th to 90th"), c("much_above", "Above the 90th")
  )
  tags$ul(class = "legend bands", `aria-label` = "Colors of the percentile bands", lapply(items, function(it) {
    tags$li(tags$span(class = "band-swatch", style = sprintf("background:%s", band_fill[[it[1]]])), it[2])
  }))
}

gage_page <- function(ctx, g) {
  days <- ctx$conditions[ctx$conditions$site_no == g$site_no, ]
  th <- ctx$thresholds[ctx$thresholds$site_no == g$site_no, ]
  # The newest day with a 7-day mean is the day of the status. Without one,
  # use the newest day with a value.
  newest <- if (!is.na(g$date)) as.Date(g$date) else if (nrow(days)) max(days$date) else ctx$newest
  wy <- water_year_of(newest)
  latest <- days[days$date == newest, ]
  have_value <- nrow(latest) == 1 && is.finite(latest$value)
  begin_year <- substr(g$record_begin, 1, 4)
  where <- function(pct, cls) {
    if (is.na(pct)) return("No percentile is available for this day.")
    sprintf("This is at the %s percentile for the day: %s.", ordinal(pct), cls)
  }
  daily_desc <- if (have_value) sprintf(
    "Daily mean flow from October 1, %d, to %s. On %s, the daily mean flow was %s cubic feet per second. %s",
    wy - 1, date_text(newest), date_text(newest), num(latest$value), where(latest$flow_pct, latest$flow_class)
  ) else "No daily values for this water year."
  week_desc <- if (have_value && !is.na(latest$mean_7day)) sprintf(
    "7-day mean flow from October 1, %d, to %s. On %s, the 7-day mean flow was %s cubic feet per second. %s",
    wy - 1, date_text(newest), date_text(newest), num(latest$mean_7day), where(latest$pct_7day, latest$drought_class)
  ) else "No 7-day means for this water year."
  recent <- head(days[order(days$date, decreasing = TRUE), ], 14)
  md <- format(newest, "%m-%d")
  today_th <- th[th$month_day == md, ]

  tagList(
    tags$nav(`aria-label` = "Breadcrumb", tags$ol(class = "breadcrumb",
      tags$li(class = "breadcrumb-item", tags$a(href = "../index.html", "Overview")),
      tags$li(class = "breadcrumb-item", tags$a(href = "../gages/index.html", "All gages")),
      tags$li(class = "breadcrumb-item active", `aria-current` = "page", g$label)
    )),
    div(class = "page-head",
      tags$h1(g$label),
      tags$p(class = "lead", sprintf(
        "USGS gage %s, %s. Drainage area: %s square miles. Daily data since %s.",
        g$site_no, g$county, num(g$drainage_area_sqmi), begin_year
      ))
    ),
    div(class = "tiles",
      tile("7-day mean flow", if (have_value) paste(num(latest$mean_7day), "ft³/s") else "No data",
           if (have_value) pct_class(latest$pct_7day, latest$drought_class) else "",
           if (have_value && isTRUE(match(latest$drought_class, drought_classes$class) <= 3)) "tile-drought" else ""),
      tile("Daily mean flow", if (have_value) paste(num(latest$value), "ft³/s") else "No data",
           if (have_value) pct_class(latest$flow_pct, latest$flow_class) else ""),
      tile("Date", if (have_value) date_text(newest) else "No data",
           if (have_value) sprintf("The value is %s.", tolower(latest$approval_status)) else ""),
      tile("Years for this day", if (nrow(today_th)) today_th$count[today_th$window == "daily"] else "",
           "The number of approved years that give the percentiles for this day.")
    ),
    legend_bands(),
    div(class = "row g-4",
      div(class = "col-lg-6", tags$figure(class = "chart-box",
        tags$figcaption(tags$h2(class = "h5", sprintf("7-day mean flow, water year %d", wy))),
        band_chart("c7", data.frame(date = days$date, value = days$mean_7day), th[th$window == "7-day", ], wy,
                   sprintf("7-day mean flow at %s, water year %d", g$label, wy), week_desc)
      )),
      div(class = "col-lg-6", tags$figure(class = "chart-box",
        tags$figcaption(tags$h2(class = "h5", sprintf("Daily mean flow, water year %d", wy))),
        band_chart("c1", data.frame(date = days$date, value = days$value), th[th$window == "daily", ], wy,
                   sprintf("Daily mean flow at %s, water year %d", g$label, wy), daily_desc)
      ))
    ),
    tags$p(class = "small", "A water year starts on October 1. The chart uses a log scale. The colored bands show the percentiles for each day of the year, from the approved USGS data. The circle shows the newest value."),
    tags$details(class = "more",
      tags$summary("Data of the newest 14 days"),
      div(class = "table-responsive", tags$table(class = "table table-sm data",
        tags$caption(class = "visually-hidden", sprintf("Flow at %s for the newest 14 days", g$label)),
        tags$thead(tags$tr(
          tags$th(scope = "col", "Date"), tags$th(scope = "col", class = "num", "Daily mean (ft³/s)"),
          tags$th(scope = "col", "Daily flow class"), tags$th(scope = "col", class = "num", "7-day mean (ft³/s)"),
          tags$th(scope = "col", class = "num", "7-day percentile"), tags$th(scope = "col", "Drought status"),
          tags$th(scope = "col", "Approval")
        )),
        tags$tbody(lapply(seq_len(nrow(recent)), function(i) {
          r <- recent[i, ]
          tags$tr(
            tags$th(scope = "row", format(r$date)), tags$td(class = "num", num(r$value)),
            tags$td(ifelse(is.na(r$flow_class), "", r$flow_class)), tags$td(class = "num", num(r$mean_7day)),
            tags$td(class = "num", ifelse(is.na(r$pct_7day), "", ordinal(r$pct_7day))),
            tags$td(ifelse(is.na(r$drought_class), "", r$drought_class)), tags$td(r$approval_status)
          )
        }))
      ))
    ),
    tags$details(class = "more",
      tags$summary(sprintf("Percentiles for %s", format(newest, "%B %e") |> gsub(pattern = "  ", replacement = " "))),
      div(class = "table-responsive", tags$table(class = "table table-sm data",
        tags$caption(class = "visually-hidden", "Percentile thresholds for the newest day of the year"),
        tags$thead(tags$tr(
          tags$th(scope = "col", "Window"),
          lapply(c("Minimum", "5th", "10th", "25th", "50th", "75th", "90th", "95th", "Maximum"),
                 function(h) tags$th(scope = "col", class = "num", h)),
          tags$th(scope = "col", class = "num", "Years")
        )),
        tags$tbody(lapply(seq_len(nrow(today_th)), function(i) {
          r <- today_th[i, ]
          tags$tr(tags$th(scope = "row", r$window),
                  lapply(c("min", "p05", "p10", "p25", "p50", "p75", "p90", "p95", "max"),
                         function(k) tags$td(class = "num", num(r[[k]]))),
                  tags$td(class = "num", r$count))
        }))
      ))
    ),
    tags$p(tags$a(href = sprintf("https://waterdata.usgs.gov/monitoring-location/USGS-%s/", g$site_no),
                  sprintf("USGS page for gage %s", g$site_no)))
  )
}

method_page <- function(ctx) {
  cmp <- cmp_counts(ctx$annual)
  share <- function(n) sprintf("%.2f%%", 100 * n / cmp$total)
  no_usgs <- sum(ctx$comparison$missing == ctx$comparison$values)
  s <- ctx$comparison
  s <- s[order(-s$explained, -s$different), ]
  tagList(
    tags$nav(`aria-label` = "Breadcrumb", tags$ol(class = "breadcrumb",
      tags$li(class = "breadcrumb-item", tags$a(href = "../index.html", "Overview")),
      tags$li(class = "breadcrumb-item active", `aria-current` = "page", "Method and proof")
    )),
    div(class = "page-head",
      tags$h1("Method and proof"),
      tags$p(class = "lead", "QDT calculates the percentiles with hyswap, the USGS package for this work. Then QDT compares each value with the value that USGS publishes.")
    ),
    div(class = "tiles",
      tile("Same", format(cmp$same, big.mark = ","), sprintf("%s of the values agree to 0.01 ft³/s.", share(cmp$same)), "tile-proof"),
      tile("Both empty", format(cmp$both, big.mark = ","), "Neither side gives a value, because the record is too short for that percentile on that day."),
      tile("Explained", format(cmp$explained, big.mark = ","), sprintf("%s of the values agree after a written rule.", share(cmp$explained))),
      tile("Different", format(cmp$different, big.mark = ","), "No rule explains these values."),
      tile("Not compared", format(cmp$missing, big.mark = ","),
           if (no_usgs > 0) sprintf("USGS publishes no percentiles for %d %s.", no_usgs, if (no_usgs == 1) "gage" else "gages") else "Only one side has a value.")
    ),
    div(class = "row g-4",
      div(class = "col-lg-6",
        tags$h2("How QDT calculates the percentiles"),
        tags$ol(
          tags$li(sprintf("The annual load selects the Virginia stream gages that have 30 years of daily data or more. Each gage must also have data in the last 30 days. On %s, %d gages agreed with these rules.", date_text(ctx$annual$run_date), ctx$annual$gages)),
          tags$li(sprintf("It downloads the full daily record of each gage from the USGS Water Data APIs: %s values.", format(ctx$annual$daily_values, big.mark = ","))),
          tags$li(sprintf("hyswap %s calculates the 5th to the 95th percentile for each day of the year, from the approved values only. It uses the Weibull plotting position, i/(n+1).", ctx$annual$hyswap)),
          tags$li("It does this for the daily mean, and for the 7-day mean that ends on each day."),
          tags$li("Each week, the site loads the newest values, with provisional values. It gives each value a percentile against the percentiles of its day of the year. The date at the top of the overview is the date of the newest values."),
          tags$li("The drought status uses the 7-day mean and the classes of USGS WaterWatch. Below the 5th percentile, the drought is severe. From the 5th to the 10th percentile, it is moderate. From the 10th to the 25th percentile, the flow is below normal. At or below the lowest value on record for the day, the drought is extreme.")
        )
      ),
      div(class = "col-lg-6",
        tags$h2("How QDT checks the percentiles"),
        tags$p("The USGS Statistics API (beta) gives the day-of-year percentiles of each gage. QDT compares each of its daily values with the USGS value."),
        tags$p("Each value that is not the same has one of these written rules:"),
        tags$ul(lapply(c("newer-approved-years", "too-few-years", "no-usgs-statistics"), function(k) {
          if (is.null(ctx$annual$rules[[k]])) return(NULL)
          tags$li(tags$strong(sprintf("%s: ", c(`newer-approved-years` = "Explained", `too-few-years` = "Both empty",
                                                  `no-usgs-statistics` = "Not compared")[[k]])), ctx$annual$rules[[k]])
        })),
        tags$p("USGS uses only approved values. When USGS approves new values, the QDT percentiles include them immediately. The USGS percentiles include them after USGS calculates its statistics again.")
      )
    ),
    tags$details(class = "more",
      tags$summary("Results for each gage"),
      div(class = "table-responsive", tags$table(class = "table table-sm data",
        tags$caption(class = "visually-hidden", "Comparison results for each gage"),
        tags$thead(tags$tr(lapply(c("Gage", "Values", "Same", "Both empty", "Explained", "Different", "Not compared"),
                                  function(h) tags$th(scope = "col", class = if (h != "Gage") "num", h)))),
        tags$tbody(lapply(seq_len(nrow(s)), function(i) {
          r <- s[i, ]
          tags$tr(tags$th(scope = "row", tags$a(href = sprintf("../gage/%s.html", r$site_no), r$site_no)),
                  lapply(c("values", "same", "both-empty", "explained", "different", "missing"),
                         function(k) tags$td(class = "num", format(r[[make.names(k)]], big.mark = ","))))
        }))
      ))
    ),
    tags$h2("Data sources"),
    tags$ul(
      tags$li(tags$a(href = "https://api.waterdata.usgs.gov/", "USGS Water Data APIs"), ": daily values, monitoring locations and time series metadata."),
      tags$li(tags$a(href = "https://api.waterdata.usgs.gov/statistics/v0/docs", "USGS Water Data Statistics API (beta)"), ": the day-of-year percentiles that USGS publishes."),
      tags$li(tags$a(href = "https://doi-usgs.github.io/hyswap/", "hyswap"), ": the USGS Python package for streamflow percentiles (public domain)."),
      tags$li(tags$a(href = "https://www.census.gov/geographies/mapping-files.html", "Census Bureau boundary files"), ": the outlines of Virginia and its counties.")
    ),
    tags$p(tags$a(href = "../data/", "Download the data files"))
  )
}

data_page <- function(ctx) {
  files <- list(
    c("status.csv", "The newest drought status and flow class of each gage."),
    c("conditions.csv", "Each day of the current and the previous water year, for each gage: the daily mean, the 7-day mean, the percentiles and the classes."),
    c("gages.csv", "The gages, with the name, the county, the location, the drainage area and the dates of the record."),
    c("thresholds.csv.gz", "The percentiles of each gage for each day of the year, for the daily mean and the 7-day mean. The file is compressed with gzip."),
    c("comparison_summary.csv", "For each gage, the number of values in each result: same as the USGS value, both empty, explained, different, or not compared."),
    c("comparison_differences.csv", "Each value that is not the same as the USGS value, with the rule that explains it."),
    c("annual.json", "When and how the annual load made the percentiles.")
  )
  tagList(
    div(class = "page-head",
      tags$h1("Data files"),
      tags$p(class = "lead", "The site uses these files. Flow values are in cubic feet per second. The data comes from the U.S. Geological Survey.")
    ),
    tags$table(class = "table table-sm data",
      tags$caption(class = "visually-hidden", "Data files for download"),
      tags$thead(tags$tr(tags$th(scope = "col", "File"), tags$th(scope = "col", "Contents"))),
      tags$tbody(lapply(files, function(f) tags$tr(tags$th(scope = "row", tags$a(href = f[1], f[1])), tags$td(f[2]))))
    )
  )
}

accessibility_page <- function(ctx) {
  tagList(
    div(class = "page-head",
      tags$h1("Accessibility"),
      tags$p(class = "lead", "QDT makes this site to agree with the Web Content Accessibility Guidelines (WCAG) 2.1, level AA.")
    ),
    tags$h2("Checks"),
    tags$ul(
      tags$li("Each build examines the pages with two automatic tools: axe and HTML_CodeSniffer. If a tool finds an error, the build stops and the site does not change."),
      tags$li("Each chart and the map have a text description. The tables on the pages give the same data as the charts and the map."),
      tags$li("The explorer has a separate automatic check of the app after R starts.")
    ),
    tags$h2("Known limits"),
    tags$ul(
      tags$li("Automatic tools find only some problems. A manual review with the DHS Trusted Tester process is not complete."),
      tags$li("The map is one image. To get the data for each gage with a keyboard or a screen reader, use the table on the All gages page.")
    ),
    tags$h2("Contact"),
    tags$p("To tell us about a problem, use the ", tags$a(href = "https://www.quantdt.com/contact/", "QDT contact page"),
           " or send an email to ", tags$a(href = "mailto:info@quantdt.com", "info@quantdt.com"), ".")
  )
}
