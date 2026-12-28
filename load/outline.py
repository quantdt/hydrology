"""Download the outlines of Virginia and its counties for the map, one time.

    python -m load.outline --out data/map

The source is the Census Bureau TIGERweb service, generalized boundaries for
the 2024 ACS at the 1:5,000,000 scale, which follow the shore. Census
boundary files are in the public domain.
"""

import argparse
import json
from pathlib import Path

from load import waterdata

SERVICE = "https://tigerweb.geo.census.gov/arcgis/rest/services/Generalized_ACS2024/State_County/MapServer"
LAYERS = {"virginia.geojson": (8, "NAME"), "counties.geojson": (12, "NAME,COUNTY")}  # States 5M, Counties 5M


def fetch(layer: int, fields: str) -> dict:
    body = waterdata.get(
        f"{SERVICE}/{layer}/query",
        {"where": "STATE='51'", "outFields": fields, "outSR": "4326", "geometryPrecision": "3", "f": "geojson"},
    )
    doc = json.loads(body)
    if not doc.get("features"):
        raise RuntimeError(f"layer {layer}: no features")
    return {"type": "FeatureCollection", "features": doc["features"]}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=Path("data/map"), help="folder to write")
    waterdata.add_cert_option(parser)
    args = parser.parse_args()
    waterdata.apply_cert_option(args)
    args.out.mkdir(parents=True, exist_ok=True)
    for name, (layer, fields) in LAYERS.items():
        doc = fetch(layer, fields)
        (args.out / name).write_text(json.dumps(doc, separators=(",", ":")) + "\n", encoding="utf-8")
        print(f"{name}: {len(doc['features'])} features")


if __name__ == "__main__":
    main()
