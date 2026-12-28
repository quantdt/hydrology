# Load-time test, lean version: shiny, bslib and base R graphics only.
# The data is synthetic. The real app reads data that the nightly load stores.
library(shiny)
library(bslib)

gages <- c(
  "S F Shenandoah River at Front Royal, VA" = "01631000",
  "Rappahannock River near Fredericksburg, VA" = "01668000",
  "James River near Richmond, VA" = "02037500"
)

flow_for <- function(id) {
  set.seed(as.integer(substr(id, 4, 8)))
  day <- 1:365
  median <- 900 + 600 * cos((day - 60) / 365 * 2 * pi)
  data.frame(
    day = day,
    p10 = median * 0.45,
    p25 = median * 0.7,
    p50 = median,
    p75 = median * 1.4,
    p90 = median * 2.1,
    flow = median * exp(cumsum(rnorm(365, 0, 0.04)))
  )
}

uswds <- bs_theme(
  version = 5,
  bg = "#ffffff", fg = "#1b1b1b",
  primary = "#005ea2", secondary = "#565c65",
  base_font = font_collection("Public Sans", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif")
)

ui <- page_sidebar(
  title = "Virginia streamflow and drought (load-time test)",
  theme = uswds,
  sidebar = sidebar(
    selectInput("gage", "Stream gage", choices = gages)
  ),
  card(
    card_header("Daily flow and percentiles"),
    plotOutput("flow_plot", height = "320px")
  ),
  p("Built by QDT with public data. Not affiliated with or endorsed by the U.S. Geological Survey.")
)

server <- function(input, output, session) {
  output$flow_plot <- renderPlot({
    d <- flow_for(input$gage)
    plot(d$day, d$p50, type = "n", ylim = range(d$p10, d$p90, d$flow),
         xlab = "Day of the year", ylab = "Flow (cubic feet per second)")
    polygon(c(d$day, rev(d$day)), c(d$p10, rev(d$p90)), col = "#d9e8f6", border = NA)
    polygon(c(d$day, rev(d$day)), c(d$p25, rev(d$p75)), col = "#73b3e7", border = NA)
    lines(d$day, d$flow, lwd = 2, col = "#1b1b1b")
  }, alt = "Chart of daily flow and the 10th to 90th percentile band")
}

shinyApp(ui, server)
