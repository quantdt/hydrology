"""Current streamflow conditions and drought status for each gage.

    python -m load.status --data data

Reads data/raw/daily_recent.csv (from load.daily --recent) and
data/thresholds.csv.gz (from load.annual). Writes:
  * data/site/conditions.csv: one row for each gage and day;
  * data/site/status.csv: the newest day of each gage.

The recent values include provisional data, as USGS uses for current
conditions. Two percentiles for each day, both calculated with hyswap:
  * flow_pct: the daily mean against the daily thresholds. The class uses the
    hyswap "NWD" schema, which copies the USGS National Water Dashboard.
  * pct_7day: the mean of the 7 days that end on the day, against the 7-day
    thresholds. The class uses the hyswap "WaterWatch_Drought" schema. At the
    25th percentile or higher, the class is "Not in drought".
"""

import argparse
from pathlib import Path

import numpy as np
import pandas as pd
from hyswap import percentiles, utils

from load.thresholds import for_window

NOT_IN_DROUGHT = "Not in drought"
FLOW_CLASSES = [
    "All-time low for this day", "Much below normal", "Below normal", "Normal",
    "Above normal", "Much above normal", "All-time high for this day",
]
DROUGHT_CLASSES = [
    "Extreme hydrologic drought", "Severe hydrologic drought", "Moderate hydrologic drought",
    "Below normal", NOT_IN_DROUGHT,
]


def percentile_of(values: pd.Series, table: pd.DataFrame) -> pd.Series:
    """hyswap's estimated percentile of each value, against its day of the year."""
    out = []
    for day, value in values.items():
        month_day = day.strftime("%m-%d")
        if pd.isna(value) or month_day not in table.index:
            out.append(np.nan)
        else:
            out.append(percentiles.calculate_variable_percentile_from_value(value, table, month_day))
    return pd.Series(out, index=values.index, dtype="float64").round(2)


def classify(pct: pd.Series, schema: str) -> pd.Series:
    frame = pd.DataFrame({"pct": pct})
    return utils.categorize_flows(frame, "pct", schema_name=schema)["flow_cat"].astype("object")


def for_site(recent: pd.DataFrame, thresholds: pd.DataFrame, site_no: str) -> pd.DataFrame:
    days = recent[recent["site_no"] == site_no].copy()
    days["date"] = pd.to_datetime(days["date"])
    days = days.set_index("date").sort_index()
    days = days.reindex(pd.date_range(days.index.min(), days.index.max(), freq="D"))
    days["site_no"] = site_no
    days["value"] = pd.to_numeric(days["value"], errors="coerce")
    # As in hyswap.utils.rolling_average: 7 values are necessary, else no mean.
    days["mean_7day"] = days["value"].rolling(7, min_periods=7).mean().round(2)
    days["flow_pct"] = percentile_of(days["value"], for_window(thresholds, site_no, "daily"))
    days["pct_7day"] = percentile_of(days["mean_7day"], for_window(thresholds, site_no, "7-day"))
    days["flow_class"] = classify(days["flow_pct"], "NWD")
    drought = classify(days["pct_7day"], "WaterWatch_Drought")
    drought[days["pct_7day"] >= 25] = NOT_IN_DROUGHT
    days["drought_class"] = drought
    days = days.rename_axis("date").reset_index()
    days["date"] = days["date"].dt.strftime("%Y-%m-%d")
    return days[[
        "site_no", "date", "value", "approval_status", "flow_pct", "flow_class",
        "mean_7day", "pct_7day", "drought_class",
    ]]


def compute(recent: pd.DataFrame, thresholds: pd.DataFrame) -> pd.DataFrame:
    sites = sorted(set(recent["site_no"]) & set(thresholds["site_no"]))
    return pd.concat([for_site(recent, thresholds, s) for s in sites], ignore_index=True)


def newest(conditions: pd.DataFrame) -> pd.DataFrame:
    """The newest day with a 7-day mean, for each gage."""
    have = conditions.dropna(subset=["pct_7day"])
    return have.sort_values("date").groupby("site_no", as_index=False).tail(1).sort_values("site_no", ignore_index=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--data", type=Path, default=Path("data"), help="data folder")
    args = parser.parse_args()
    recent = pd.read_csv(args.data / "raw" / "daily_recent.csv", dtype={"site_no": str, "value": str}, keep_default_na=False)
    thresholds = pd.read_csv(args.data / "thresholds.csv.gz", dtype={"site_no": str})
    conditions = compute(recent, thresholds)
    out = args.data / "site"
    out.mkdir(parents=True, exist_ok=True)
    conditions.to_csv(out / "conditions.csv", index=False, lineterminator="\n")
    status = newest(conditions)
    status.to_csv(out / "status.csv", index=False, lineterminator="\n")
    print(f"status for {len(status)} gages, newest day {status['date'].max()}")
    print(status["drought_class"].value_counts().to_string())


if __name__ == "__main__":
    main()
