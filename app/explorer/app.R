# The explorer: an R Shiny app that runs in the browser with Shinylive.
# It uses only shiny, bslib and base R graphics, so that it starts as fast
# as possible. site/explorer.R copies the data (data.rds) and the theme
# (theme.R) into this folder before the export.
suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
})

source("theme.R")
d <- readRDS("data.rds")
gages <- d$gages
cond <- d$conditions
th <- d$thresholds
choices <- setNames(gages$site_no, sprintf("%s (%s)", gages$label, gages$site_no))
newest <- max(cond$date)
water_year_of <- function(day) as.integer(format(day, "%Y")) + (as.integer(format(day, "%m")) >= 10)
wy_now <- water_year_of(newest)
years <- c(wy_now, wy_now - 1)
driest <- head(gages$site_no[order(gages$pct_7day)], 3)
line_colors <- c("#1a4480", "#b50909", "#008817", "#936f38")
ordinal <- function(p) {
  p <- floor(p) # rounded down, so that the number agrees with the class
  paste0(p, ifelse(p %% 100 %in% 11:13, "th", c("th", "st", "nd", "rd", rep("th", 6))[p %% 10 + 1]))
}

ui <- page_navbar(
  title = "Streamflow explorer",
  theme = qdt_theme(),
  lang = "en",
  # Not fillable: the page grows with its cards, and the footer comes after
  # them. A fillable page keeps the footer at the bottom of the window, so
  # tall cards cover it.
  fillable = FALSE,
  nav_panel(
    "Compare gages",
    # Cards, not a sidebar: the resize handle of a bslib sidebar has no
    # aria-valuenow, which axe reports as a WCAG violation.
    layout_columns(
      col_widths = c(3, 9), fill = FALSE,
      class = "align-items-start", # each card keeps its own height
      card(
        card_header("Choices"),
        selectizeInput("compare", "Gages (up to 4)", choices = choices, selected = driest, multiple = TRUE,
                       options = list(maxItems = 4)),
        p(class = "small", "The chart shows the percentile of the 7-day mean flow for each day. A low percentile means a dry period for that time of the year.")
      ),
      card(
        card_header(sprintf("Percentile of the 7-day mean flow, water years %d and %d", wy_now - 1, wy_now)),
        plotOutput("compare_plot", height = "380px"),
        uiOutput("compare_note")
      )
    )
  ),
  nav_panel(
    "One gage",
    layout_columns(
      col_widths = c(3, 9), fill = FALSE,
      class = "align-items-start", # each card keeps its own height
      card(
        card_header("Choices"),
        selectInput("site", "Gage", choices = choices, selected = driest[1]),
        radioButtons("window", "Flow", choices = c("7-day mean" = "7-day", "Daily mean" = "daily")),
        radioButtons("wy", "Water year", choices = setNames(years, paste("Water year", years))),
        # No icon: the default icon has an aria-label on an <i> element with
        # role="presentation", which axe reports (aria-prohibited-attr).
        downloadButton("download", "Download the data (CSV)", icon = NULL)
      ),
      div(
        card(
          card_header(textOutput("one_title")),
          plotOutput("one_plot", height = "380px"),
          p(class = "small", "Log scale. The bands show the percentiles for each day of the year, from the approved USGS data.")
        ),
        card(card_header("Newest 10 days"), tableOutput("one_table"))
      )
    )
  ),
  # The link to the overview is in the footer, not in the navbar: the navbar
  # is a tab list, and a tab list can hold only tabs (axe aria-required-children).
  footer = div(
    class = "container-fluid small py-2",
    tags$p(class = "mb-1", tags$a(href = "../index.html", "Back to the overview")),
    tags$p(class = "mb-0", "Built by QDT with public data. Not affiliated with or endorsed by the U.S. Geological Survey. The newest values are provisional.")
  )
)

label_of <- function(site) gages$label[match(site, gages$site_no)]

server <- function(input, output, session) {
  output$compare_plot <- renderPlot({
    req(length(input$compare) > 0)
    start <- as.Date(sprintf("%d-10-01", wy_now - 2))
    par(mar = c(4, 4.5, 1, 1), family = "sans", cex = 1.05)
    plot(NA, xlim = c(start, newest), ylim = c(0, 100), xaxt = "n", xlab = "", ylab = "Percentile", las = 1)
    rect(start, 0, newest, 5, col = "#f4d3d5", border = NA)
    rect(start, 5, newest, 10, col = "#fbe3cc", border = NA)
    rect(start, 10, newest, 25, col = "#fdf1d6", border = NA)
    abline(h = c(5, 10, 25, 50, 75), col = "#ffffff")
    months <- seq(start, newest, by = "3 months")
    axis(1, at = months, labels = format(months, "%b %Y"))
    for (i in seq_along(input$compare)) {
      x <- cond[cond$site_no == input$compare[i], ]
      lines(x$date, x$pct_7day, col = line_colors[i], lwd = 2.5, lty = i)
    }
    legend("topleft", legend = label_of(input$compare), col = line_colors[seq_along(input$compare)],
           lty = seq_along(input$compare), lwd = 2.5, bg = "#ffffff", cex = 0.9)
  }, alt = reactive(paste(
    "Line chart of the percentile of the 7-day mean flow for", paste(label_of(input$compare), collapse = ", "),
    "from October 1,", wy_now - 2, "to", format(newest, "%B %d, %Y"), "."
  )))

  output$compare_note <- renderUI({
    req(length(input$compare) > 0)
    x <- cond[cond$site_no %in% input$compare & cond$date == newest, ]
    x <- x[match(input$compare, x$site_no), ]
    tags$ul(class = "small mb-0", lapply(seq_len(nrow(x)), function(i) {
      tags$li(sprintf("%s: %s percentile on %s. %s.", label_of(x$site_no[i]),
                      ifelse(is.na(x$pct_7day[i]), "no", ordinal(x$pct_7day[i])), format(newest, "%B %d"),
                      ifelse(is.na(x$drought_class[i]), "No status", x$drought_class[i])))
    }))
  })

  one <- reactive({
    x <- cond[cond$site_no == input$site, ]
    wy <- as.integer(input$wy)
    x <- x[water_year_of(x$date) == wy, ]
    list(days = x, wy = wy, th = th[th$site_no == input$site & th$window == input$window, ])
  })

  output$one_title <- renderText({
    sprintf("%s, %s flow, water year %s", label_of(input$site),
            if (input$window == "daily") "daily mean" else "7-day mean", input$wy)
  })

  output$one_plot <- renderPlot({
    o <- one()
    start <- as.Date(sprintf("%d-10-01", o$wy - 1))
    all <- seq(start, as.Date(sprintf("%d-09-30", o$wy)), by = "day")
    b <- o$th[match(format(all, "%m-%d"), o$th$month_day), ]
    value <- if (input$window == "daily") o$days$value else o$days$mean_7day
    ys <- c(b$p10, b$p90, value)
    ys <- ys[is.finite(ys) & ys > 0]
    lo <- min(ys) / 1.6; hi <- max(ys) * 1.6
    par(mar = c(4, 5, 1, 1), family = "sans", cex = 1.05)
    plot(NA, xlim = range(all), ylim = c(lo, hi), log = "y", xaxt = "n", xlab = "", ylab = "Cubic feet per second", las = 1)
    band <- function(a, z, col) polygon(c(all, rev(all)), c(pmax(a, lo), rev(pmin(z, hi))), col = col, border = NA)
    rect(min(all), lo, max(all), hi, col = band_fill[["much_above"]], border = NA)
    band(rep(lo, length(all)), b$p10, band_fill[["much_below"]])
    band(b$p10, b$p25, band_fill[["below"]])
    band(b$p25, b$p75, band_fill[["normal"]])
    band(b$p75, b$p90, band_fill[["above"]])
    months <- seq(start, max(all), by = "month")
    axis(1, at = months, labels = format(months, "%b"))
    lines(o$days$date, value, lwd = 2.5, col = "#1b1b1b")
    legend("topleft", fill = unname(band_fill), border = "#565c65", cex = 0.85, bg = "#ffffff",
           legend = c("Below 10th", "10th to 25th", "25th to 75th", "75th to 90th", "Above 90th"))
  }, alt = reactive(sprintf("Chart of the %s flow at %s in water year %s, with the percentile bands for each day of the year.",
                            if (input$window == "daily") "daily mean" else "7-day mean", label_of(input$site), input$wy)))

  output$one_table <- renderTable({
    x <- one()$days
    x <- head(x[order(x$date, decreasing = TRUE), ], 10)
    data.frame(
      Date = format(x$date),
      `Daily mean (ft³/s)` = x$value,
      `7-day mean (ft³/s)` = x$mean_7day,
      `7-day percentile` = as.integer(floor(x$pct_7day)), # a whole number, as on the site
      `Drought status` = x$drought_class,
      check.names = FALSE
    )
  }, striped = TRUE, na = "")

  output$download <- downloadHandler(
    filename = function() sprintf("usgs-%s-wy%s.csv", input$site, input$wy),
    content = function(file) write.csv(one()$days, file, row.names = FALSE)
  )
}

shinyApp(ui, server)
