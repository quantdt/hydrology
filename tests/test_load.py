"""Tests of the data load and the analysis. They use no network."""

from datetime import date

import numpy as np
import pandas as pd
import pytest

from load import compare, daily, gages, status, thresholds


def synthetic_daily(site_no="00000001", years=range(1991, 2021), provisional_from=None) -> pd.DataFrame:
    """One value for each day. On each day of the year, the value is the year minus 1990."""
    days = pd.date_range(f"{years[0]}-01-01", f"{years[-1]}-12-31", freq="D")
    frame = pd.DataFrame({
        "site_no": site_no,
        "date": days.strftime("%Y-%m-%d"),
        "value": (days.year - 1990).astype(float).astype(str),
        "approval_status": "Approved",
        "qualifier": "",
    })
    if provisional_from:
        frame.loc[frame["date"] >= provisional_from, "approval_status"] = "Provisional"
    return frame


def test_water_year_start():
    assert daily.water_year_start(date(2026, 12, 28)) == date(2026, 10, 1)
    assert daily.water_year_start(date(2026, 9, 30)) == date(2025, 10, 1)
    assert daily.water_year_start(date(2026, 12, 28), years_back=1) == date(2025, 10, 1)


def test_select_keeps_active_long_records():
    table = pd.DataFrame({
        "monitoring_location_id": ["USGS-A", "USGS-B", "USGS-C"],
        "begin": pd.to_datetime(["1950-10-01", "2000-10-01", "1950-10-01"]),
        "end": pd.to_datetime(["2026-12-27", "2026-12-27", "2020-09-30"]),
    })
    chosen = gages.select(date(2026, 12, 28), table)
    assert chosen["monitoring_location_id"].tolist() == ["USGS-A"]


def test_thresholds_use_weibull_and_approved_values():
    frame = synthetic_daily(provisional_from="2020-01-01")
    table = thresholds.compute(frame)
    jan1 = table[(table["window"] == "daily") & (table["month_day"] == "01-01")].iloc[0]
    values = np.arange(1, 30)  # 1991 to 2019 approved: values 1 to 29
    assert int(jan1["count"]) == 29
    assert float(jan1["p50"]) == pytest.approx(np.percentile(values, 50, method="weibull"))
    assert float(jan1["p10"]) == pytest.approx(np.percentile(values, 10, method="weibull"))


def test_compare_explains_newer_approved_years():
    frame = synthetic_daily()
    table = thresholds.compute(frame)
    ours = table[(table["window"] == "daily") & (table["month_day"] == "06-15")].iloc[0]
    older = np.arange(1, 30)  # USGS calculated before the 2020 value was approved
    usgs = pd.DataFrame({
        "site_no": "00000001",
        "month_day": ["06-15", "06-15", "01-01"],
        "percentile": [50, 90, 50],
        "usgs_value": [
            np.round(np.percentile(older, 50, method="weibull"), 2),
            np.round(np.percentile(older, 90, method="weibull"), 2) + 5,  # no rule explains this
            float(table[(table["window"] == "daily") & (table["month_day"] == "01-01")].iloc[0]["p50"]),
        ],
        "usgs_count": [29, 29, int(ours["count"])],
    })
    judged = compare.judge(compare.pairs(table, usgs), frame)
    result = judged.dropna(subset=["usgs_value"]).set_index(["month_day", "percentile"])["result"]
    assert result[("06-15", 50)] == "explained"
    assert result[("06-15", 90)] == "different"
    assert result[("01-01", 50)] == "same"
    assert judged["result"].isin(["missing", "both-empty"]).sum() == 366 * 7 - 3
    assert (judged["rule"] == "no-usgs-statistics").sum() == 0  # USGS has values for this gage


def test_compare_both_empty_and_no_usgs_statistics():
    frame = synthetic_daily()
    table = thresholds.compute(frame)
    usgs = pd.DataFrame({"site_no": ["00000001"], "month_day": ["01-01"], "percentile": [50],
                         "usgs_value": [float(table[(table["window"] == "daily") & (table["month_day"] == "01-01")].iloc[0]["p50"])],
                         "usgs_count": [30]})
    other = synthetic_daily(site_no="00000002")
    both = pd.concat([frame, other], ignore_index=True)
    table2 = thresholds.compute(both)
    pairs = compare.pairs(table2, usgs)
    pairs.loc[(pairs["site_no"] == "00000001") & (pairs["month_day"] == "02-29") & (pairs["percentile"] == 5), ["qdt_value", "usgs_value"]] = np.nan
    judged = compare.judge(pairs, both)
    row = judged[(judged["site_no"] == "00000001") & (judged["month_day"] == "02-29") & (judged["percentile"] == 5)].iloc[0]
    assert row["result"] == "both-empty" and row["rule"] == "too-few-years"
    second = judged[(judged["site_no"] == "00000002") & (judged["result"] == "missing")]
    assert len(second) > 0 and (second["rule"] == "no-usgs-statistics").all()
    assert set(compare.summary(judged).columns) == {"site_no", "values", *compare.RESULTS}


def flat_thresholds(site_no="00000001") -> pd.DataFrame:
    """Thresholds that are the same on each day: min 0, p05 5, ..., p95 95, max 100."""
    rows = []
    for window in thresholds.WINDOWS:
        for md in pd.date_range("2024-01-01", "2024-12-31").strftime("%m-%d"):
            row = {"site_no": site_no, "window": window, "month_day": md, "min": 0.0, "max": 100.0,
                   "mean": 50.0, "count": 30, "start_yr": 1991, "end_yr": 2020}
            row.update({f"p{p:02d}": float(p) for p in thresholds.PERCENTILES})
            rows.append(row)
    return pd.DataFrame(rows)


@pytest.mark.parametrize("value, flow_class, drought_class", [
    (0.0, "All-time low for this day", "Extreme hydrologic drought"),
    (3.0, "Much below normal", "Severe hydrologic drought"),
    (7.0, "Much below normal", "Moderate hydrologic drought"),
    (20.0, "Below normal", "Below normal"),
    (50.0, "Normal", "Not in drought"),
    (80.0, "Above normal", "Not in drought"),
    (93.0, "Much above normal", "Not in drought"),
    (100.0, "All-time high for this day", "Not in drought"),
])
def test_status_classes(value, flow_class, drought_class):
    days = pd.date_range("2026-12-01", "2026-12-14").strftime("%Y-%m-%d")
    recent = pd.DataFrame({"site_no": "00000001", "date": days, "value": str(value),
                           "approval_status": "Provisional", "qualifier": ""})
    out = status.compute(recent, flat_thresholds())
    last = status.newest(out).iloc[0]
    assert last["date"] == "2026-12-14"
    assert last["flow_class"] == flow_class
    assert last["drought_class"] == drought_class


def test_no_7day_mean_with_a_gap():
    days = pd.date_range("2026-12-01", "2026-12-14").strftime("%Y-%m-%d")
    recent = pd.DataFrame({"site_no": "00000001", "date": days, "value": "50",
                           "approval_status": "Provisional", "qualifier": ""})
    recent = recent[recent["date"] != "2026-12-12"]
    out = status.compute(recent, flat_thresholds()).set_index("date")
    assert pd.isna(out.loc["2026-12-14", "mean_7day"])
    assert out.loc["2026-12-11", "mean_7day"] == 50.0
