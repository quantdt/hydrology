"""Download USGS daily mean discharge for the showcase gages.

    python -m load.daily --gages data/gages.csv --start 1900-01-01 --out data/raw/daily_full.csv.gz
    python -m load.daily --gages data/gages.csv --recent --out data/raw/daily_recent.csv

--recent asks for the current and the previous water year. A water year
starts on October 1. The output has one row for each gage and day, with
provisional values. The analysis decides which values to use.
"""

import argparse
from datetime import date
from pathlib import Path

import pandas as pd

from load import waterdata

COLUMNS = ["site_no", "date", "value", "approval_status", "qualifier"]


def water_year_start(day: date, years_back: int = 0) -> date:
    """October 1 that starts the water year of `day`, minus `years_back` years."""
    year = day.year if day.month >= 10 else day.year - 1
    return date(year - years_back, 10, 1)


def fetch_site(site_no: str, start: date, end: date, s=None) -> pd.DataFrame:
    """Daily mean discharge of one gage. Splits the time span if it is too long for one page."""
    try:
        frame = waterdata.get_csv(
            "daily",
            {
                "monitoring_location_id": f"USGS-{site_no}",
                "parameter_code": "00060",
                "statistic_id": "00003",
                "time": f"{start.isoformat()}/{end.isoformat()}",
                "properties": "time,value,approval_status,qualifier",
            },
            s,
        )
    except RuntimeError as error:
        if "fill one page" not in str(error) or (end - start).days < 3650:
            raise
        middle = start + (end - start) / 2
        return pd.concat([fetch_site(site_no, start, middle, s), fetch_site(site_no, middle + pd.Timedelta(days=1), end, s)])
    frame = frame.rename(columns={"time": "date"})
    frame.insert(0, "site_no", site_no)
    return frame


def fetch(sites: list[str], start: date, end: date) -> pd.DataFrame:
    s = waterdata.session()
    parts = []
    for number, site_no in enumerate(sites, 1):
        parts.append(fetch_site(site_no, start, end, s))
        if number % 25 == 0:
            print(f"{number} of {len(sites)} gages")
    out = pd.concat(parts, ignore_index=True)[COLUMNS]
    out = out.drop_duplicates(["site_no", "date"], keep="last")
    return out.sort_values(["site_no", "date"], ignore_index=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--gages", type=Path, required=True, help="gages.csv from load.gages")
    parser.add_argument("--out", type=Path, required=True, help="CSV file to write (.gz to compress)")
    parser.add_argument("--start", type=date.fromisoformat, help="first day")
    parser.add_argument("--end", type=date.fromisoformat, default=date.today(), help="last day (default: today)")
    parser.add_argument("--recent", action="store_true", help="start at the previous water year")
    parser.add_argument("--sites", nargs="*", help="only these gages (for tests)")
    waterdata.add_cert_option(parser)
    args = parser.parse_args()
    waterdata.apply_cert_option(args)
    if args.recent == bool(args.start):
        parser.error("give --start or --recent, not both")
    start = water_year_start(args.end, years_back=1) if args.recent else args.start
    sites = pd.read_csv(args.gages, dtype={"site_no": str})["site_no"].tolist()
    if args.sites:
        sites = [s for s in sites if s in set(args.sites)]
    frame = fetch(sites, start, args.end)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    frame.to_csv(args.out, index=False, lineterminator="\n")
    print(f"{len(frame)} values for {frame['site_no'].nunique()} gages, {start} to {args.end}")


if __name__ == "__main__":
    main()
