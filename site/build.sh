#!/usr/bin/env bash
# Builds the whole site into _site/. GitHub Actions runs this as the
# build-command of the Site workflow. It also runs on a computer.
set -euo pipefail

# The load-data job gives data/raw/daily_recent.csv. Without it (a pull
# request, or a local build), download the values without a key.
if [ ! -f data/raw/daily_recent.csv ]; then
  echo "No daily_recent.csv, so download it without a key"
  python -m load.daily --gages data/gages.csv --recent --out data/raw/daily_recent.csv
fi

python -m load.status --data data
Rscript site/build.R data _site
Rscript site/explorer.R data _site

# The Shinylive editor page is not part of the site.
rm -rf _site/explorer/edit

# Accessibility check of the explorer, after R starts in the browser (see
# checks/explorer-a11y.mjs). It runs in GitHub Actions, or when you set
# EXPLORER_CHECK=1 and CHROME_PATH.
if [ -n "${GITHUB_ACTIONS:-}" ] || [ "${EXPLORER_CHECK:-}" = "1" ]; then
  export CHROME_PATH="${CHROME_PATH:-$(command -v google-chrome || command -v google-chrome-stable || command -v chromium)}"
  npm install --no-save --no-package-lock --no-audit --no-fund --prefix checks \
    puppeteer-core@24.43.1 axe-core@4.14.1
  node checks/explorer-a11y.mjs --dir _site --base "${BASE_PATH:-/hydrology/}"
fi
