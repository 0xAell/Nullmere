#!/usr/bin/env python3
"""Checks the links between the repository's Markdown files: each names a
tracked file or folder, in its own case, and each #section a heading there.
Links to the web are left alone, so it needs no network.

    scripts/check-links.py
    scripts/check-links.py --self-test
"""
import os
import re
import subprocess
import sys
from urllib.parse import unquote

LINK = re.compile(r"\]\(<?([^)\s>]+)>?(?:\s+\"[^\"]*\")?\)|\b(?:href|src|srcset)=\"([^\"\s]+)\"")
OUTSIDE = re.compile(r"[a-z][a-z0-9+.-]*:|//", re.IGNORECASE)
FENCE = re.compile(r"\s*(`{3,}|~{3,})")


def prose(text):
    """The lines outside fenced code, each with its number."""
    fence = None
    for number, line in enumerate(text.splitlines(), 1):
        mark = FENCE.match(line)
        if mark and fence is None:
            fence = mark[1]
        elif mark and mark[1].startswith(fence):
            fence = None
        elif fence is None:
            yield number, line


def anchors(text):
    """The anchors GitHub gives a file's headings, repeats numbered."""
    found = set(re.findall(r"\b(?:id|name)=\"([^\"]+)\"", text))
    seen = {}
    for _, line in prose(text):
        heading = re.match(r" {0,3}#{1,6}\s+(.*?)\s*#*$", line)
        if heading:
            words = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", heading[1])
            slug = re.sub(r"[^\w\- ]", "", words.lower()).replace(" ", "-")
            count = seen.get(slug, 0)
            seen[slug] = count + 1
            found.add(f"{slug}-{count}" if count else slug)
    return found


def broken(pages, tracked):
    """What is wrong with the links of pages (path to text)."""
    places = {"."} | set(tracked)
    for path in tracked:
        while path := os.path.dirname(path):
            places.add(path)
    for page, text in pages.items():
        for number, line in prose(text):
            for match in LINK.finditer(re.sub(r"`[^`]*`", "", line)):
                link = match[1] or match[2]
                if OUTSIDE.match(link):
                    continue
                path, _, section = unquote(link).partition("#")
                target = os.path.normpath(os.path.join(os.path.dirname(page), path)) if path else page
                if target not in places:
                    yield f"{page}:{number}: {link}: no such file"
                elif section and target in pages and section not in anchors(pages[target]):
                    yield f"{page}:{number}: {link}: no such section"


def self_test():
    fence = "`" * 3
    pages = {
        "README.md": "[a](docs/A.md#the-first-one) [b](docs/) [c](https://example.com/x)\n"
                     f"{fence}\n[code](nowhere.md)\n{fence}\n[d](docs/a.md)\n[e](docs/A.md#third)",
        "docs/A.md": "# The *first*, one\n## Again\n## Again\n[f](#again-1) [g](../README.md)\n[h](#again-2)",
    }
    assert list(broken(pages, list(pages))) == [
        "README.md:5: docs/a.md: no such file",
        "README.md:6: docs/A.md#third: no such section",
        "docs/A.md:5: #again-2: no such section",
    ], list(broken(pages, list(pages)))
    print("check-links self-test passed")


def main(argv):
    if argv == ["--self-test"]:
        self_test()
        return 0
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    tracked = [path for path in subprocess.check_output(["git", "ls-files", "-z"], text=True).split("\0") if path]
    pages = {}
    for path in tracked:
        if path.endswith(".md"):
            with open(path, encoding="utf-8") as handle:
                pages[path] = handle.read()
    problems = list(broken(pages, tracked))
    for problem in problems:
        print(f"error: {problem}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
