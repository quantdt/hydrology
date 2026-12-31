# Virginia Streamflow and Drought

This showcase gives the drought status of each long-record USGS stream gage in Virginia. The site gets the newest daily values each week. QDT calculates the percentiles with the USGS method, and proves that they agree with the USGS values.

**Live demo:** [quantdt.github.io/hydrology](https://quantdt.github.io/hydrology/)

> Built by QDT with public data. Not affiliated with or endorsed by the U.S. Geological Survey.

## What it shows

- **A static site that opens immediately.** The first page shows the number of gages in drought, a map of all gages and the gages with the lowest flows. Each gage has a page with two charts: the 7-day mean flow and the daily mean flow. The charts show the flow on the percentile bands for each day of the year.
- **An explorer.** The explorer is an R Shiny app that runs in the browser with Shinylive. It compares the gages and the water years. It needs approximately 30 seconds to start, because R starts in the browser. For this reason, the site does not depend on it.
- **The USGS method.** [hyswap](https://doi-usgs.github.io/hyswap/), the USGS package for streamflow percentiles, calculates the percentiles for each day of the year. It uses the approved daily values and the Weibull plotting position, i/(n+1). The drought classes come from USGS WaterWatch, and the flow classes come from the USGS National Water Dashboard.
- **Proof.** QDT compares each daily percentile with the value that the USGS Statistics API (beta) publishes. Each value is the same, or a written rule explains the difference. The **Method and proof** page gives the results.
- **Standards:**
  - WCAG 2.1 AA. Each build examines the pages with axe and HTML_CodeSniffer.
  - The colors and the font of the U.S. Web Design System (USWDS), in a bslib theme.
  - A software bill of materials (SBOM, CycloneDX) for each push and each release.
  - `code.json` metadata for the SHARE IT Act, and the Apache 2.0 license.
  - Documents in ASD-STE100 Simplified Technical English (see [STYLE.md](STYLE.md)).
  - A Cloud Foundry `manifest.yml`, so that an agency can deploy the site on cloud.gov.
- **Codes:** NAICS 541715 and 541690. PSC R425.

## Data sources

| Source | Use | Terms |
| --- | --- | --- |
| [USGS Water Data APIs](https://api.waterdata.usgs.gov/) | Daily values, monitoring locations and time series metadata | Public domain. The newest values are provisional, and USGS can change them. |
| [USGS Water Data Statistics API (beta)](https://api.waterdata.usgs.gov/statistics/v0/docs) | The day-of-year percentiles that USGS publishes, for the proof | Public domain |
| [hyswap](https://github.com/DOI-USGS/hyswap) | The percentile calculation and the classes | CC0 1.0 (public domain) |
| [Census Bureau TIGERweb](https://tigerweb.geo.census.gov/) | The outlines of Virginia and its counties (2024 ACS, 1:5,000,000) | Public domain |

## Stack

- **Data load and analysis (`load/`):** Python 3.12, requests, pandas and hyswap. The USGS client (`load/waterdata.py`) starts from the migrated scripts of Showcase 3 ([quantdt/usgs-waterservice](https://github.com/quantdt/usgs-waterservice)).
- **Static site (`site/`):** R, htmltools, bslib and jsonlite. The charts and the map are SVG that the code writes. Each chart has a text description, and each page has the data in a table.
- **Explorer (`app/explorer/`):** R, shiny, bslib and base R graphics, exported with shinylive.
- **Hosts:** GitHub Actions and GitHub Pages.

### Run it on your computer

1. Make a Python environment in the repository folder: `python -m venv .venv`.
2. Install the packages: `.venv/Scripts/python -m pip install -r requirements.txt`. On Linux or macOS, use `.venv/bin/python`.
3. Optional: put a USGS Water Data API key in the environment variable `USGS_API_KEY`. Without a key, USGS accepts 1,000 requests each hour. The code sends the key only in the `X-Api-Key` header.
4. Install R and the R packages `shinylive`, `shiny`, `bslib`, `htmltools` and `jsonlite`.
5. Run `bash site/build.sh`. It downloads the newest values, calculates the status and builds the site into `_site/`.
6. To examine the site, run `python -m http.server --directory _site`. Then open <http://localhost:8000/>.

If your network examines secure connections, run `pip install truststore`, and add `--system-certs` to each `python -m load...` command.

## Data updates

| Workflow | When it runs | What it does |
| --- | --- | --- |
| `site.yml` | Each Wednesday at 09:23 UTC, at each push to `main`, and when you start it | The `load-data` job downloads the newest daily values with the key. The `site` job calculates the status without the key, builds the site and the explorer, checks them, and deploys them to GitHub Pages. |
| `annual.yml` | Each year on November 15, when the code in `load/` changes, and when you start it | It selects the gages, downloads their full daily records, calculates the percentiles and compares them with the USGS values. It commits the results in `data/` to `main`, and then starts `site.yml`. |
| `tests.yml` | At each push and each pull request | It runs the tests in `tests/`. The tests use no network. |
| `docs-style.yml` | At each push and each pull request | It runs the STE check on the documents. |
| `sbom.yml`, `secret-scan.yml` | At each push. The secret scan also runs each Wednesday at 06:41 UTC. | The SBOM and the secret scan from the template |

## Folders

| Folder | Contents |
| --- | --- |
| `load/` | The Python data load and analysis |
| `site/` | The R build of the static site, its styles and the build script |
| `app/` | The theme, and the explorer app |
| `data/` | The gages, the percentiles, the comparison with USGS and the map outlines. The annual load writes them. The weekly data goes to `data/raw/` and `data/site/`, which git ignores. |
| `tests/` | The tests of the data load and the analysis |
| `spikes/` | The Shinylive load-time test of December 28, 2026 |

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). The USGS data, hyswap and the Census boundaries are in the public domain.
