# Load-time test, full version: shiny, bslib, ggplot2 and leaflet.
# The data is synthetic. The real app reads data that the nightly load stores.
library(shiny)
library(bslib)
library(ggplot2)
library(leaflet)

gages <- data.frame(
  id = c("01631000", "01668000", "02037500"),
  name = c(
    "S F Shenandoah River at Front Royal, VA",
    "Rappahannock River near Fredericksburg, VA",
    "James River near Richmond, VA"
  ),
  lat = c(38.914, 38.322, 37.563),
  lon = c(-78.211, -77.518, -77.547)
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
    selectInput("gage", "Stream gage", choices = setNames(gages$id, gages$name))
  ),
  layout_columns(
    card(card_header("Gage locations"), leafletOutput("map", height = "320px")),
    card(card_header("Daily flow and percentiles"), plotOutput("flow_plot", height = "320px"))
  ),
  p("Built by QDT with public data. Not affiliated with or endorsed by the U.S. Geological Survey.")
)

server <- function(input, output, session) {
  output$map <- renderLeaflet({
    leaflet(gages) |>
      addTiles() |>
      addCircleMarkers(~lon, ~lat, label = ~name, radius = 7, color = "#005ea2")
  })
  output$flow_plot <- renderPlot({
    d <- flow_for(input$gage)
    ggplot(d, aes(day)) +
      geom_ribbon(aes(ymin = p10, ymax = p90), fill = "#d9e8f6") +
      geom_ribbon(aes(ymin = p25, ymax = p75), fill = "#73b3e7") +
      geom_line(aes(y = flow), linewidth = 0.8) +
      labs(x = "Day of the year", y = "Flow (cubic feet per second)") +
      theme_minimal(base_size = 13)
  }, alt = "Chart of daily flow and the 10th to 90th percentile band")
}

shinyApp(ui, server)
