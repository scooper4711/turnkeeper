#!/usr/bin/env python3
"""Lists the sentences of pf2e's and sf2e's GM Screen pages that the app's rules text lacks.

The pages carry part of GM Core's text, so they check the files in Sources/TurnkeeperUI/Resources/Rules, which are
extracted from the books. Every line listed has to be explained or fixed. Needs Field Guide's imported catalog.

usage: scripts/check-rules-text.py <path to field-guide/Generated/catalog.sqlite> <kind>[=<page name>] ...
"""

import html
import re
import sqlite3
import sys
from contextlib import closing
from pathlib import Path

RULES = Path(__file__).parent.parent / "Sources/TurnkeeperUI/Resources/Rules"
FOLDERS = {"pf2e": "pathfinder", "sf2e": "starfinder"}
PAGES = {"victoryPoints": "Victory Points"}
PLAIN = str.maketrans({"’": "'", "‘": "'", "“": '"', "”": '"', "–": "-", "—": "-", "‑": "-", " ": " "})


def normalized(text: str) -> str:
    """Words only: no markup marks, and the two sources' dashes, quotes and spaces alike."""
    return " ".join(re.sub(r"[*#>|]", " ", text.translate(PLAIN)).split())


def sentences(page: str) -> list[str]:
    """The page's sentences, headings and table cells."""
    body = re.sub(r"<header.*?</header>|<p><em>Section:.*?</p>", " ", page, flags=re.S)
    pieces = re.split(r"</(?:p|h\d|li|td|th|caption)>", body)
    texts = [normalized(html.unescape(re.sub(r"<[^>]+>", "", piece))) for piece in pieces]
    return [sentence for text in texts for sentence in re.split(r"(?<=[.!?]) ", text) if sentence]


def missing(catalog: sqlite3.Connection, system: str, kind: str, page_name: str) -> list[str]:
    """The page's sentences that the file doesn't have. Exits when there is no such page."""
    row = catalog.execute(
        "SELECT html FROM entries WHERE system = ? AND category = 'gmScreen' AND name = ?", (system, page_name)
    ).fetchone()
    if row is None:
        sys.exit(f"{system} has no GM Screen page named {page_name!r}")
    ours = normalized((RULES / FOLDERS[system] / f"{kind}.md").read_text(encoding="utf-8"))
    return [sentence for sentence in sentences(row[0]) if sentence not in ours]


def main() -> None:
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    # The path as a file URI, escaped: a "?" or "#" in it could otherwise add options, such as another mode.
    catalog_uri = Path(sys.argv[1]).resolve().as_uri() + "?mode=ro"
    with closing(sqlite3.connect(catalog_uri, uri=True)) as catalog:
        for argument in sys.argv[2:]:
            kind, _, page_name = argument.partition("=")
            if not re.fullmatch(r"\w+", kind):
                sys.exit(f"{kind!r} is not a kind of rules text, such as victoryPoints")
            for system in FOLDERS:
                absent = missing(catalog, system, kind, page_name or PAGES.get(kind, kind.capitalize()))
                print(f"{FOLDERS[system]} {kind}: {len(absent)} missing")
                for sentence in absent:
                    print(f"  {sentence}")


if __name__ == "__main__":
    main()
