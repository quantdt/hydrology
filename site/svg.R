# SVG charts and the map, written by hand, as in County Trends. Each SVG has
# role="img", a <title> and a <desc>, and each page also gives the data in
# a table. htmltools escapes all text.

svg_tag <- function(name, ...) htmltools::tag(name, list(...))
fmt <- function(x, digits = 1) formatC(x, format = "f", digits = digits)

# Numbers for people: 1,234 or 12.3.
num <- function(x) {
  ifelse(is.na(x), "No data",
    ifelse(abs(x) >= 100, formatC(round(x), format = "d", big.mark = ","),
      formatC(signif(x, 3), format = "fg", big.mark = ",")
    )
  )
}

# Percentiles are shown as whole numbers, rounded down. The classes start at
# whole percentiles (for example below normal is 10 or more, and less than 25),
# so the number agrees with the class: 24.6 is "24th", below normal.
ordinal <- function(p) {
  p <- floor(p)
  suffix <- ifelse(p %% 100 %in% 11:13, "th",
    c("th", "st", "nd", "rd", rep("th", 6))[p %% 10 + 1]
  )
  paste0(p, suffix)
}

# Log-scale ticks (1, 2, 5 times a power of 10) between lo and hi.
log_ticks <- function(lo, hi) {
  powers <- seq(floor(log10(lo)), ceiling(log10(hi)))
  ticks <- sort(as.vector(outer(c(1, 2, 5), 10^powers)))
  ticks <- ticks[ticks >= lo & ticks <= hi]
  if (length(ticks) > 6) ticks <- ticks[ticks %in% 10^powers | ticks %in% (2 * 10^powers)]
  if (length(ticks) > 6) ticks <- ticks[ticks %in% 10^powers]
  ticks
}

water_year_of <- function(day) as.integer(format(day, "%Y")) + (as.integer(format(day, "%m")) >= 10)

# A chart of one water year: the percentile bands of each day, and the values.
#   days: data.frame(date = Date, value = numeric), the values to draw
#   th:   thresholds of one gage and window (month_day, p10, p25, p75, p90, ...)
band_chart <- function(id, days, th, water_year, title, desc, width = 620, height = 300) {
  start <- as.Date(sprintf("%d-10-01", water_year - 1))
  end <- as.Date(sprintf("%d-09-30", water_year))
  all_days <- seq(start, end, by = "day")
  md <- format(all_days, "%m-%d")
  b <- th[match(md, th$month_day), ]
  days <- days[days$date >= start & days$date <= end, ]

  left <- 64; right <- 12; top <- 10; bottom <- 34
  pw <- width - left - right; ph <- height - top - bottom
  floor_value <- 0.01
  values <- c(b$p10, b$p90, days$value)
  values <- values[is.finite(values) & values > 0]
  lo <- max(floor_value, min(values) / 1.6)
  hi <- max(values) * 1.6
  x <- function(d) left + as.numeric(d - start) / as.numeric(end - start) * pw
  y <- function(v) top + (1 - (log10(pmax(v, lo)) - log10(lo)) / (log10(hi) - log10(lo))) * ph

  band <- function(lower, upper, fill) {
    ok <- is.finite(lower) & is.finite(upper)
    if (!any(ok)) return(NULL)
    xs <- x(all_days[ok]); yl <- y(lower[ok]); yu <- y(upper[ok])
    pts <- c(paste(fmt(xs), fmt(yu), sep = ","), rev(paste(fmt(xs), fmt(yl), sep = ",")))
    svg_tag("polygon", points = paste(pts, collapse = " "), fill = fill)
  }
  lines <- function(d) {
    if (nrow(d) == 0) return(NULL)
    gap <- c(TRUE, diff(as.numeric(d$date)) > 1) | !is.finite(d$value)
    segments <- split(d[is.finite(d$value), ], cumsum(gap)[is.finite(d$value)])
    lapply(segments, function(s) {
      if (nrow(s) == 1) {
        return(svg_tag("circle", cx = fmt(x(s$date)), cy = fmt(y(s$value)), r = "2", fill = "#1b1b1b"))
      }
      svg_tag("polyline",
        points = paste(fmt(x(s$date)), fmt(y(s$value)), sep = ",", collapse = " "),
        fill = "none", stroke = "#1b1b1b", `stroke-width` = "2", `stroke-linejoin` = "round"
      )
    })
  }
  ticks <- log_ticks(lo, hi)
  months <- seq(start, end, by = "month")
  newest <- if (nrow(days)) days[which.max(days$date), ] else NULL

  svg_tag("svg",
    id = id, class = "chart", role = "img", viewBox = sprintf("0 0 %d %d", width, height),
    `aria-labelledby` = paste0(id, "-t ", id, "-d"),
    svg_tag("title", id = paste0(id, "-t"), title),
    svg_tag("desc", id = paste0(id, "-d"), desc),
    svg_tag("rect", x = left, y = top, width = pw, height = ph, fill = band_fill[["much_above"]]),
    band(rep(lo, length(all_days)), b$p10, band_fill[["much_below"]]),
    band(b$p10, b$p25, band_fill[["below"]]),
    band(b$p25, b$p75, band_fill[["normal"]]),
    band(b$p75, b$p90, band_fill[["above"]]),
    lapply(ticks, function(t) list(
      svg_tag("line", x1 = left, x2 = left + pw, y1 = fmt(y(t)), y2 = fmt(y(t)), stroke = "#ffffff", `stroke-width` = "1"),
      svg_tag("text", x = left - 6, y = fmt(y(t) + 4), `text-anchor` = "end", class = "tick", num(t))
    )),
    lapply(months, function(m) list(
      svg_tag("line", x1 = fmt(x(m)), x2 = fmt(x(m)), y1 = top + ph, y2 = top + ph + 4, stroke = "#565c65"),
      svg_tag("text", x = fmt(x(m) + 2), y = top + ph + 18, class = "tick", format(m, "%b"))
    )),
    svg_tag("text",
      class = "axis", transform = sprintf("translate(14 %s) rotate(-90)", fmt(top + ph / 2)),
      `text-anchor` = "middle", "Cubic feet per second"
    ),
    lines(days),
    if (!is.null(newest) && is.finite(newest$value)) {
      svg_tag("circle", cx = fmt(x(newest$date)), cy = fmt(y(newest$value)), r = "5",
              fill = "#ffffff", stroke = "#1b1b1b", `stroke-width` = "2")
    },
    svg_tag("rect", x = left, y = top, width = pw, height = ph, fill = "none", stroke = "#565c65")
  )
}

# Map projection: longitude scaled by the cosine of the middle latitude.
project <- function(lon, lat, box) {
  k <- cos(mean(box$lat) * pi / 180)
  sx <- box$width / ((box$lon[2] - box$lon[1]) * k)
  sy <- box$height / (box$lat[2] - box$lat[1])
  s <- min(sx, sy)
  list(x = (lon - box$lon[1]) * k * s, y = (box$lat[2] - lat) * s)
}

geo_path <- function(geometry, box) {
  polys <- if (geometry$type == "Polygon") list(geometry$coordinates) else geometry$coordinates
  rings <- unlist(lapply(polys, function(p) p), recursive = FALSE)
  paste(vapply(rings, function(r) {
    m <- matrix(as.numeric(unlist(r)), ncol = 2, byrow = TRUE)
    pt <- project(m[, 1], m[, 2], box)
    paste0("M", paste(fmt(pt$x), fmt(pt$y), sep = ",", collapse = "L"), "Z")
  }, ""), collapse = "")
}

marker <- function(shape, cx, cy, size, fill) {
  switch(shape,
    triangle = svg_tag("polygon",
      points = sprintf("%s,%s %s,%s %s,%s", fmt(cx - size), fmt(cy - size * 0.8), fmt(cx + size),
                       fmt(cy - size * 0.8), fmt(cx), fmt(cy + size)),
      fill = fill, stroke = "#1b1b1b", `stroke-width` = "1.2"
    ),
    diamond = svg_tag("polygon",
      points = sprintf("%s,%s %s,%s %s,%s %s,%s", fmt(cx), fmt(cy - size), fmt(cx + size), fmt(cy),
                       fmt(cx), fmt(cy + size), fmt(cx - size), fmt(cy)),
      fill = fill, stroke = "#1b1b1b", `stroke-width` = "1.2"
    ),
    svg_tag("circle", cx = fmt(cx), cy = fmt(cy), r = fmt(size * 0.6), fill = fill,
            stroke = "#565c65", `stroke-width` = "1")
  )
}

legend_marker <- function(shape, fill) {
  svg_tag("svg", class = "swatch", viewBox = "0 0 20 20", `aria-hidden` = "true", focusable = "false",
          marker(shape, 10, 10, 7, fill))
}

drought_map <- function(points, state, counties, title, desc, width = 720, height = 330) {
  box <- list(lon = c(-83.75, -75.2), lat = c(36.5, 39.5), width = width, height = height)
  pt <- project(points$longitude, points$latitude, box)
  cls <- drought_classes[match(points$drought_class, drought_classes$class), ]
  order <- order(-match(points$drought_class, drought_classes$class)) # driest drawn last, on top
  svg_tag("svg",
    id = "map", class = "map", role = "img", viewBox = sprintf("0 0 %d %d", width, height),
    `aria-labelledby` = "map-t map-d",
    svg_tag("title", id = "map-t", title),
    svg_tag("desc", id = "map-d", desc),
    lapply(counties$features, function(f) {
      svg_tag("path", d = geo_path(f$geometry, box), fill = "#f6f6f6", stroke = "#c6cace", `stroke-width` = "0.6")
    }),
    lapply(state$features, function(f) {
      svg_tag("path", d = geo_path(f$geometry, box), fill = "none", stroke = "#565c65", `stroke-width` = "1.2")
    }),
    lapply(order, function(i) {
      size <- if (cls$shape[i] == "circle") 6 else 7
      svg_tag("g", class = "gage", `data-href` = sprintf("gage/%s.html", points$site_no[i]),
        svg_tag("title", sprintf("%s: %s", points$label[i], cls$short[i])),
        marker(cls$shape[i], pt$x[i], pt$y[i], size, cls$color[i])
      )
    })
  )
}
