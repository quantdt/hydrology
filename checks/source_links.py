"""Stops the site build if a page links to the source code.

QDT rule (NG, December 2026): a demo on www.quantdt.com shows no link to its
source code, to its repository on GitHub, or to the logs of its runs. The
repository can become private.

The check reads each HTML page of the built site and the explorer app
(app.json, which holds the text of the app). It does not read the Shinylive
and webR program files, because they are not pages. The explorer check
(checks/explorer-a11y.mjs) also examines the app after R starts.

    python checks/source_links.py _site
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

# Each item: the text to find (lower case) and the name in the message.
FORBIDDEN = (("github.com", "a link to github.com"), ("source code", 'the words "Source code"'))


def problems(site: Path) -> list[str]:
    """Returns one line for each forbidden text in each page of the site."""
    found = []
    files = sorted(site.rglob("*.html")) + sorted(site.rglob("app.json"))
    for path in files:
        rel = path.relative_to(site).as_posix()
        if "shinylive/" in rel:
            continue
        text = path.read_text(encoding="utf-8", errors="replace").lower()
        for needle, name in FORBIDDEN:
            if needle in text:
                found.append(f"{rel} shows {name}")
    return found


def main(argv: list[str]) -> int:
    site = Path(argv[1] if len(argv) > 1 else "_site")
    if not site.is_dir():
        print(f"No site folder {site}")
        return 1
    found = problems(site)
    annotate = os.environ.get("GITHUB_ACTIONS") == "true"
    for line in found:
        if annotate:
            print(f"::error title=Source code link::{line}. A QDT demo shows no link to its source code.")
        else:
            print(line)
    pages = len(list(site.rglob("*.html")))
    print(f"Source code links: {len(found)} found in {pages} pages")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
