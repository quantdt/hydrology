"""Compare the QDT (hyswap) daily thresholds with the percentiles that USGS publishes.

Each pair of values gets one result:
  * same: the two values agree to 0.01 cubic feet per second;
  * explained: the values agree after one written rule in RULES;
  * different: no rule explains the difference;
  * missing: one side has no value.
"""

import numpy as np
import pandas as pd

from load.thresholds import PERCENTILES, approved_series

TOLERANCE = 0.01  # cubic feet per second; both sides give values to 2 decimals

RULES = {
    "newer-approved-years": (
        "USGS has fewer years for this day than QDT. USGS calculated its statistics before the "
        "newest values for this day were approved. Without those newest years, the QDT value is the same."
    ),
}


def pairs(thresholds: pd.DataFrame, usgs: pd.DataFrame) -> pd.DataFrame:
    """One row for each gage, day of the year and percentile."""
    ours = thresholds[thresholds["window"] == "daily"]
    ours = ours.melt(
        id_vars=["site_no", "month_day", "count"],
        value_vars=[f"p{p:02d}" for p in PERCENTILES],
        var_name="percentile",
        value_name="qdt_value",
    )
    ours["percentile"] = ours["percentile"].str[1:].astype(int)
    ours = ours.rename(columns={"count": "qdt_count"})
    ours["qdt_value"] = pd.to_numeric(ours["qdt_value"], errors="coerce")
    out = ours.merge(usgs, on=["site_no", "month_day", "percentile"], how="outer")
    return out.sort_values(["site_no", "month_day", "percentile"], ignore_index=True)


def by_day_of_year(daily: pd.DataFrame, site_no: str) -> dict[str, np.ndarray]:
    """Approved values of one gage for each month-day, oldest year first."""
    series = approved_series(daily, site_no)
    keys = series.index.strftime("%m-%d")
    return {month_day: group["value"].to_numpy() for month_day, group in series.groupby(keys)}


def without_newest(values: np.ndarray, drop: int, percentile: int) -> float:
    """The Weibull percentile of the values, without the `drop` newest years."""
    if drop > 0:
        values = values[:-drop]
    return float(np.round(np.percentile(values, percentile, method="weibull"), 2))


def judge(table: pd.DataFrame, daily: pd.DataFrame) -> pd.DataFrame:
    table = table.copy()
    table["result"] = "different"
    table["rule"] = ""
    table["qdt_value_by_rule"] = np.nan
    missing = table["qdt_value"].isna() | table["usgs_value"].isna()
    table.loc[missing, "result"] = "missing"
    same = ~missing & ((table["qdt_value"] - table["usgs_value"]).abs() <= TOLERANCE)
    table.loc[same, "result"] = "same"
    candidates = table[(table["result"] == "different") & (table["usgs_count"] < table["qdt_count"])]
    cache: dict[str, dict[str, np.ndarray]] = {}
    for index, row in candidates.iterrows():
        site_no = row["site_no"]
        if site_no not in cache:
            cache = {site_no: by_day_of_year(daily, site_no)}  # keep one gage in memory
        drop = int(row["qdt_count"] - row["usgs_count"])
        value = without_newest(cache[site_no][row["month_day"]], drop, int(row["percentile"]))
        table.at[index, "qdt_value_by_rule"] = value
        if abs(value - row["usgs_value"]) <= TOLERANCE:
            table.at[index, "result"] = "explained"
            table.at[index, "rule"] = "newer-approved-years"
    return table


def summary(judged: pd.DataFrame) -> pd.DataFrame:
    """One row for each gage, with the number of values in each result."""
    counts = judged.pivot_table(index="site_no", columns="result", values="percentile", aggfunc="count", fill_value=0)
    for column in ["same", "explained", "different", "missing"]:
        if column not in counts.columns:
            counts[column] = 0
    counts["values"] = counts[["same", "explained", "different", "missing"]].sum(axis=1)
    return counts[["values", "same", "explained", "different", "missing"]].reset_index()
