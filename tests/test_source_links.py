"""Tests of checks/source_links.py: the live demo shows no link to the source
code (QDT rule, NG, December 2026)."""

import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("source_links", ROOT / "checks" / "source_links.py")
source_links = importlib.util.module_from_spec(spec)
spec.loader.exec_module(source_links)


def page(site: Path, rel: str, body: str) -> None:
    path = site / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(f"<!DOCTYPE html><html><body>{body}</body></html>", encoding="utf-8")


def test_a_clean_site_passes(tmp_path):
    page(tmp_path, "index.html", '<a href="https://www.quantdt.com/contact/">QDT contact page</a>')
    page(tmp_path, "gage/01631000.html", '<a href="https://doi-usgs.github.io/hyswap/">hyswap</a>')
    assert source_links.problems(tmp_path) == []
    assert source_links.main(["", str(tmp_path)]) == 0


def test_a_link_to_github_fails(tmp_path):
    page(tmp_path, "accessibility/index.html", '<a href="https://GitHub.com/quantdt/hydrology/issues">issues</a>')
    assert source_links.problems(tmp_path) == ["accessibility/index.html shows a link to github.com"]
    assert source_links.main(["", str(tmp_path)]) == 1


def test_the_words_source_code_fail(tmp_path):
    page(tmp_path, "index.html", '<a href="https://example.com/">Source code</a>')
    assert source_links.problems(tmp_path) == ['index.html shows the words "Source code"']


def test_the_explorer_app_text_is_examined(tmp_path):
    (tmp_path / "explorer").mkdir()
    (tmp_path / "explorer" / "app.json").write_text('[{"content": "tags$a(href = \\"https://github.com/x\\")"}]', encoding="utf-8")
    assert source_links.problems(tmp_path) == ["explorer/app.json shows a link to github.com"]


def test_shinylive_program_files_are_not_examined(tmp_path):
    page(tmp_path, "explorer/shinylive/webr/console.html", "See https://github.com/r-wasm/webr")
    assert source_links.problems(tmp_path) == []
