"""Select the Virginia stream gages for the showcase.

A gage is in the showcase if its primary daily mean discharge series
  * is active: it has a value in the last ACTIVE_DAYS days, and
  * is long: it starts at least MIN_YEARS years before the run date.
USGS WaterWatch used gages with at least 30 years of record for percentiles.

    python -m load.gages --out data/gages.csv
"""

import argparse
from datetime import date, timedelta
from pathlib import Path

import pandas as pd

from load import waterdata

STATE_CODE = "51"  # Virginia
BBOX = "-83.7,36.5,-75.2,39.5"  # longitude and latitude limits around Virginia
MIN_YEARS = 30
ACTIVE_DAYS = 30
COLUMNS = [
    "site_no", "name", "county", "latitude", "longitude", "drainage_area_sqmi",
    "huc", "record_begin", "record_end",
]


def state_streams(s=None) -> set[str]:
    """IDs of all stream monitoring locations in the state."""
    pages = waterdata.get_pages(
        "monitoring-locations",
        {"state_code": STATE_CODE, "site_type_code": "ST", "properties": "id", "skipGeometry": "true"},
        s,
    )
    return {f["properties"]["id"] for f in waterdata.features(pages)}


def series(s=None) -> pd.DataFrame:
    """Primary daily mean discharge series for the state, one row for each gage.

    The v1 metadata collection has no state filter. So this asks for the
    series in a box around the state, and keeps the stream locations in it.
    """
    pages = waterdata.get_pages(
        "time-series-metadata",
        {
            "bbox": BBOX,
            "parameter_code": "00060",  # discharge, cubic feet per second
            "statistic_id": "00003",  # daily mean
            "properties": "monitoring_location_id,begin,end,primary,computation_period_identifier",
            "skipGeometry": "true",
        },
        s,
    )
    rows = [f["properties"] for f in waterdata.features(pages)]
    frame = pd.DataFrame(rows)
    frame = frame[frame["monitoring_location_id"].isin(state_streams(s))]
    frame = frame[(frame["primary"] == "Primary") & (frame["computation_period_identifier"] == "Daily")]
    frame["begin"] = pd.to_datetime(frame["begin"].str[:10])
    frame["end"] = pd.to_datetime(frame["end"].str[:10])
    # If a gage has more than one series, keep the longest span.
    frame = frame.sort_values("begin").groupby("monitoring_location_id", as_index=False).agg(
        begin=("begin", "min"), end=("end", "max")
    )
    return frame


def locations(ids: list[str], s=None) -> pd.DataFrame:
    """Name, place and drainage area of each gage."""
    rows = []
    for start in range(0, len(ids), 50):
        chunk = ids[start:start + 50]
        pages = waterdata.get_pages(
            "monitoring-locations",
            {
                "id": ",".join(chunk),
                "properties": "id,monitoring_location_name,county_name,drainage_area,hydrologic_unit_code",
            },
            s,
        )
        for f in waterdata.features(pages):
            p = f["properties"]
            lon, lat = f["geometry"]["coordinates"][:2]
            rows.append({
                "monitoring_location_id": p["id"],
                "name": p["monitoring_location_name"],
                "county": p["county_name"],
                "latitude": round(lat, 5),
                "longitude": round(lon, 5),
                "drainage_area_sqmi": p["drainage_area"],
                "huc": p["hydrologic_unit_code"],
            })
    return pd.DataFrame(rows)


def select(run_date: date, table: pd.DataFrame) -> pd.DataFrame:
    """Apply the active and long-record rules to the series table."""
    active_from = pd.Timestamp(run_date - timedelta(days=ACTIVE_DAYS))
    begin_by = pd.Timestamp(run_date.replace(year=run_date.year - MIN_YEARS))
    keep = table[(table["end"] >= active_from) & (table["begin"] <= begin_by)]
    return keep.sort_values("monitoring_location_id", ignore_index=True)


def build(run_date: date) -> pd.DataFrame:
    s = waterdata.session()
    chosen = select(run_date, series(s))
    places = locations(chosen["monitoring_location_id"].tolist(), s)
    out = chosen.merge(places, on="monitoring_location_id", how="left", validate="one_to_one")
    if out["name"].isna().any():
        missing = out.loc[out["name"].isna(), "monitoring_location_id"].tolist()
        raise RuntimeError(f"no location record for {missing}")
    out["site_no"] = out["monitoring_location_id"].str.removeprefix("USGS-")
    out["record_begin"] = out["begin"].dt.strftime("%Y-%m-%d")
    out["record_end"] = out["end"].dt.strftime("%Y-%m-%d")
    return out[COLUMNS]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, required=True, help="CSV file to write")
    parser.add_argument("--date", type=date.fromisoformat, default=date.today(), help="run date (default: today)")
    waterdata.add_cert_option(parser)
    args = parser.parse_args()
    waterdata.apply_cert_option(args)
    table = build(args.date)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    table.to_csv(args.out, index=False, lineterminator="\n")
    print(f"{len(table)} gages")


if __name__ == "__main__":
    main()
