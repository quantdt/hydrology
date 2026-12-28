"""The day-of-year percentiles that USGS publishes (Statistics API, beta).

USGS calculates them from approved daily mean discharge. The API gives the
5th, 10th, 25th, 50th, 75th, 90th and 95th percentiles, and the number of
years (sample_count), for each day of the year.
"""

import pandas as pd

from load import waterdata

COLUMNS = ["site_no", "month_day", "percentile", "usgs_value", "usgs_count"]


def for_site(site_no: str, s=None) -> pd.DataFrame:
    found = waterdata.get_stats(
        "observationNormals",
        {
            "monitoring_location_id": f"USGS-{site_no}",
            "parameter_code": "00060",
            "computation_type": "percentile",
            "normal_type": "DOY",
        },
        s,
    )
    rows = []
    for feature in found:
        for series in feature["properties"]["data"]:
            if series.get("parent_statistic_id") != "00003":  # daily mean only
                continue
            for day in series["values"]:
                for percentile, value in zip(day["percentiles"], day["values"]):
                    rows.append({
                        "site_no": site_no,
                        "month_day": day["time_of_year"],
                        "percentile": int(float(percentile)),
                        "usgs_value": float(value) if value not in (None, "") else None,
                        "usgs_count": day["sample_count"],
                    })
    return pd.DataFrame(rows, columns=COLUMNS)


def fetch(sites: list[str]) -> pd.DataFrame:
    s = waterdata.session()
    parts = [for_site(site_no, s) for site_no in sites]
    out = pd.concat(parts, ignore_index=True)
    return out.sort_values(["site_no", "month_day", "percentile"], ignore_index=True)
