"""The annual load: gages, full daily records, thresholds and the USGS comparison.

    python -m load.annual --data data

Run it once a year, after USGS approves the values of the last water year,
or by hand. It writes these files, which git keeps:
  * data/gages.csv: the gages of the showcase (see load.gages);
  * data/thresholds.csv.gz: the QDT (hyswap) thresholds for each gage, window and day;
  * data/usgs_percentiles.csv.gz: the percentiles that USGS publishes;
  * data/comparison/summary.csv and data/comparison/differences.csv;
  * data/annual.json: when and how the files were made.
The full daily records go to data/raw/, which git ignores.
"""

import argparse
import json
from datetime import date, datetime, timezone
from importlib.metadata import version
from pathlib import Path

import pandas as pd

from load import compare, daily, gages, thresholds, usgs_stats, waterdata

FIRST_DAY = date(1850, 1, 1)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--data", type=Path, default=Path("data"), help="data folder")
    parser.add_argument("--date", type=date.fromisoformat, default=date.today(), help="run date (default: today)")
    parser.add_argument("--sites", nargs="*", help="only these gages (for tests)")
    parser.add_argument("--reuse-raw", action="store_true", help="use data/raw/daily_full.csv.gz if it exists")
    waterdata.add_cert_option(parser)
    args = parser.parse_args()
    waterdata.apply_cert_option(args)

    table = gages.build(args.date)
    if args.sites:
        table = table[table["site_no"].isin(args.sites)]
    sites = table["site_no"].tolist()
    args.data.mkdir(parents=True, exist_ok=True)
    table.to_csv(args.data / "gages.csv", index=False, lineterminator="\n")
    print(f"{len(sites)} gages")

    raw = args.data / "raw" / "daily_full.csv.gz"
    if args.reuse_raw and raw.exists():
        full = pd.read_csv(raw, dtype=str, keep_default_na=False)
    else:
        full = daily.fetch(sites, FIRST_DAY, args.date)
        raw.parent.mkdir(parents=True, exist_ok=True)
        full.to_csv(raw, index=False, lineterminator="\n")
    full = full[full["site_no"].isin(sites)]
    print(f"{len(full)} daily values")

    found = thresholds.compute(full)
    found.to_csv(args.data / "thresholds.csv.gz", index=False, lineterminator="\n")

    usgs = usgs_stats.fetch(sites)
    usgs.to_csv(args.data / "usgs_percentiles.csv.gz", index=False, lineterminator="\n")

    judged = compare.judge(compare.pairs(found, usgs), full)
    out = args.data / "comparison"
    out.mkdir(exist_ok=True)
    compare.summary(judged).to_csv(out / "summary.csv", index=False, lineterminator="\n")
    judged[judged["result"] != "same"].to_csv(out / "differences.csv", index=False, lineterminator="\n")

    totals = judged["result"].value_counts().to_dict()
    manifest = {
        "run_date": args.date.isoformat(),
        "made_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "gages": len(sites),
        "daily_values": int(len(full)),
        "approved_daily_values": int((full["approval_status"] == "Approved").sum()),
        "first_day": str(full["date"].min()),
        "last_day": str(full["date"].max()),
        "hyswap": version("hyswap"),
        "comparison": {k: int(totals.get(k, 0)) for k in ["same", "explained", "different", "missing"]},
        "rules": compare.RULES,
    }
    (args.data / "annual.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest["comparison"]))


if __name__ == "__main__":
    main()
