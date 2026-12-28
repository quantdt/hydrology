# The look of the static site and of the explorer: a bslib (Bootstrap 5)
# theme with the colors and the font of the U.S. Web Design System (USWDS).
# QDT sites are not government sites, so there is no government banner,
# seal or .gov notice.

qdt_theme <- function(font = bslib::font_collection(
                        "Public Sans", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif")) {
  bslib::bs_theme(
    version = 5,
    bg = "#ffffff",
    fg = "#1b1b1b",
    primary = "#005ea2", # USWDS primary
    secondary = "#565c65", # USWDS base-dark
    success = "#008817", # USWDS green-cool-60v: 4.5:1 on white
    info = "#00687d",
    warning = "#936f38",
    danger = "#b50909", # USWDS red-60v
    base_font = font,
    "link-color" = "#005ea2",
    "border-radius" = "0.25rem",
    "font-size-base" = "1rem"
  )
}

# Drought classes (7-day mean), in order from driest. Colors from the hyswap
# "WaterWatch_Drought" schema, with a darker "Below normal" so that each
# marker has a dark outline and a 3:1 contrast with the map.
drought_classes <- data.frame(
  class = c(
    "Extreme hydrologic drought", "Severe hydrologic drought",
    "Moderate hydrologic drought", "Below normal", "Not in drought"
  ),
  short = c("Extreme drought", "Severe drought", "Moderate drought", "Below normal", "Not in drought"),
  color = c("#fc0d1b", "#af2327", "#fd9941", "#fecb6e", "#ffffff"),
  shape = c("triangle", "triangle", "triangle", "diamond", "circle"),
  stringsAsFactors = FALSE
)

# Flow classes (daily mean), from the hyswap "NWD" schema, which copies the
# USGS National Water Dashboard.
flow_classes <- data.frame(
  class = c(
    "All-time low for this day", "Much below normal", "Below normal", "Normal",
    "Above normal", "Much above normal", "All-time high for this day"
  ),
  color = c("#e82f3e", "#b24249", "#e8ac49", "#44f24e", "#5fd7d9", "#2641f1", "#1f296b"),
  stringsAsFactors = FALSE
)

# Light versions of the flow class colors, for the bands behind the lines.
band_fill <- c(
  much_below = "#f4d3d5", below = "#f9e6c4", normal = "#dff5dd",
  above = "#d4f1f2", much_above = "#d6dcfb"
)
