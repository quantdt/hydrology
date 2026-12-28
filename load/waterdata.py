"""A small client for the USGS Water Data APIs.

This file starts from migrated/waterdata.py in quantdt/usgs-waterservice
(Showcase 3, commit 2b21be2, Apache License 2.0). Showcase 7 adds:
  * get_csv(), for large daily records in the smaller CSV format;
  * the Statistics API (beta), for the day-of-year percentiles that USGS
    publishes.

The API key goes only in the X-Api-Key header, never in a URL, and no
function prints or saves a request URL.
"""

import io
import json
import os
import time

import pandas as pd
import requests

BASE = "https://api.waterdata.usgs.gov/ogcapi/v1"
STATS_BASE = "https://api.waterdata.usgs.gov/statistics/v0"
TRANSIENT = {429, 500, 502, 503, 504}
CSV_LIMIT = 50000  # the largest page size that the daily collection accepts


def add_cert_option(parser) -> None:
    """Add --system-certs to a command line parser."""
    parser.add_argument(
        "--system-certs",
        action="store_true",
        help="trust the operating system's certificates (needs `pip install truststore`); "
        "use it if your network examines secure connections",
    )


def apply_cert_option(args) -> None:
    """Use the system certificates for --system-certs, or when QDT_SYSTEM_CERTS=1."""
    if getattr(args, "system_certs", False) or os.environ.get("QDT_SYSTEM_CERTS") == "1":
        import truststore

        truststore.inject_into_ssl()


def session() -> requests.Session:
    s = requests.Session()
    s.headers["User-Agent"] = "qdt-hydrology (+https://github.com/quantdt/hydrology)"
    key = os.environ.get("USGS_API_KEY")
    if key:
        s.headers["X-Api-Key"] = key  # a header, never a URL parameter
    return s


def get(url: str, params: dict | None = None, s: requests.Session | None = None, attempts: int = 4) -> bytes:
    """GET one response, retrying temporary failures."""
    s = s or session()
    for attempt in range(1, attempts + 1):
        try:
            response = s.get(url, params=params, timeout=300)
            if response.status_code not in TRANSIENT:
                response.raise_for_status()
                return response.content
            problem = f"HTTP {response.status_code}"
            # On a rate limit, USGS says how many seconds to wait.
            wait = response.headers.get("Retry-After", "")
            if response.status_code == 429 and wait.isdigit() and attempt < attempts:
                print(f"rate limit: waiting {min(int(wait), 3600)} s")
                time.sleep(min(int(wait), 3600) + 1)
                continue
        except (requests.ConnectionError, requests.Timeout) as error:
            if isinstance(error, requests.exceptions.SSLError):
                raise
            problem = type(error).__name__
        if attempt == attempts:
            raise RuntimeError(f"{problem} after {attempts} attempts")
        time.sleep(30 * attempt)
    raise AssertionError("unreachable")


def get_pages(collection: str, params: dict, s: requests.Session | None = None) -> list[bytes]:
    """GET every page of a collection query, following `next` links."""
    s = s or session()
    pages, url, query = [], f"{BASE}/collections/{collection}/items", {"f": "json", "limit": 10000, **params}
    while url:
        body = get(url, query, s)
        pages.append(body)
        links = json.loads(body).get("links", [])
        url = next((link["href"] for link in links if link.get("rel") == "next"), None)
        query = None  # the next link carries the whole query
    return pages


def features(pages: list[bytes]) -> list[dict]:
    """All features from a list of pages."""
    found = []
    for page in pages:
        doc = json.loads(page)
        found.extend(doc["features"] if "features" in doc else [doc])
    return found


def get_csv(collection: str, params: dict, s: requests.Session | None = None) -> pd.DataFrame:
    """GET one CSV page. Fail if the page is full, because then rows are missing."""
    query = {"f": "csv", "limit": CSV_LIMIT, "skipGeometry": "true", **params}
    body = get(f"{BASE}/collections/{collection}/items", query, s)
    frame = pd.read_csv(io.BytesIO(body), dtype=str, keep_default_na=False)
    if len(frame) >= CSV_LIMIT:
        raise RuntimeError(f"{collection}: {len(frame)} rows fill one page; ask for a shorter time span")
    return frame.drop(columns=[c for c in ("x", "y") if c in frame.columns])


def get_stats(endpoint: str, params: dict, s: requests.Session | None = None) -> list[dict]:
    """GET every page of a Statistics API query, following next_token."""
    s = s or session()
    found, url, query = [], f"{STATS_BASE}/{endpoint}", {"page_size": 1000, **params}
    while True:
        doc = json.loads(get(url, query, s))
        found.extend(doc.get("features", []))
        nxt = doc.get("next")
        if not nxt:
            return found
        if str(nxt).startswith("http"):
            url, query = nxt, None  # a full link carries the whole query
        else:
            query = {**query, "next_token": nxt}
