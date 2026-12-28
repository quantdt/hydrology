"""Day-of-year percentile thresholds, calculated with hyswap (USGS).

For each gage and each day of the year (month-day), the thresholds are the
5th, 10th, 25th, 50th, 75th, 90th and 95th percentiles of all approved daily
mean values on that day, with the Weibull plotting position i/(n+1). This is
the hyswap default, and the USGS Statistics API uses the same method.

Two windows:
  * daily: the daily mean value;
  * 7-day: the mean of the 7 days that end on the day. USGS WaterWatch used
    this window for its drought map.
"""

import pandas as pd
from hyswap import percentiles

PERCENTILES = [5, 10, 25, 50, 75, 90, 95]
WINDOWS = ["daily", "7-day"]
COLUMNS = ["site_no", "window", "month_day", "min"] + [f"p{p:02d}" for p in PERCENTILES] + [
    "max", "mean", "count", "start_yr", "end_yr",
]


def approved_series(daily: pd.DataFrame, site_no: str) -> pd.DataFrame:
    """Approved daily values of one gage, with a date index."""
    days = daily[(daily["site_no"] == site_no) & (daily["approval_status"] == "Approved")].copy()
    days["value"] = pd.to_numeric(days["value"], errors="coerce")
    days = days.dropna(subset=["value"])
    days["date"] = pd.to_datetime(days["date"])
    return days.set_index("date")[["value"]].sort_index()


def for_site(daily: pd.DataFrame, site_no: str, window: str) -> pd.DataFrame:
    series = approved_series(daily, site_no)
    table = percentiles.calculate_variable_percentile_thresholds_by_day(
        series, "value", percentiles=PERCENTILES, method="weibull", window_width=window
    )
    table = table.reset_index().rename(columns={"index": "month_day"})
    table.insert(0, "window", window)
    table.insert(0, "site_no", site_no)
    return table


def compute(daily: pd.DataFrame) -> pd.DataFrame:
    """Thresholds for each gage, window and day of the year."""
    parts = [for_site(daily, site_no, window) for site_no in sorted(daily["site_no"].unique()) for window in WINDOWS]
    out = pd.concat(parts, ignore_index=True)[COLUMNS]
    for column in ["count", "start_yr", "end_yr"]:
        out[column] = pd.to_numeric(out[column], errors="coerce").astype("Int64")
    return out


def for_window(thresholds: pd.DataFrame, site_no: str, window: str) -> pd.DataFrame:
    """The thresholds of one gage and window, indexed by month-day, as hyswap expects."""
    rows = thresholds[(thresholds["site_no"] == site_no) & (thresholds["window"] == window)]
    return rows.drop(columns=["site_no", "window"]).set_index("month_day")
