#!/usr/bin/env python3
"""Sanitize a live Noctalia v5 settings.toml into a portable seed.

Usage: sanitize_noctalia.py <input settings.toml> <output settings.toml.tmpl>

What it does:
  - Replaces the current user's home path with __HOME__ (installer substitutes).
  - Drops [wallpaper] tables and [[wallpaper.favorite]] entries (wallpapers are
    not shipped; theme.source falls back to "builtin" until one is picked).
  - Drops [lockscreen_widgets] tables (placed per monitor/output; Noctalia
    recreates defaults).
  - Drops shell.avatar_path (points at a private local image).
  - Keeps everything else: bar, dock, idle, nightlight, theme, plugins, etc.

Never pass the whole state dir: state.toml, clipboard/ and plugin data are private.
"""
import os
import re
import sys

SKIP_PREFIXES = (
    "[wallpaper",
    "[[wallpaper",
    "[lockscreen_widgets",
    "[[lockscreen_widgets",
)
HEADER_RE = re.compile(r"^\[+.*\]+\s*$")


def sanitize(text: str) -> str:
    home = os.path.expanduser("~")
    out = [
        "# Portable Noctalia v5 seed (sanitized by scripts/lib/sanitize_noctalia.py).",
        "# The home-directory placeholder is replaced with the target user's home by install.sh.",
        "",
    ]
    skipped = False
    section = ""
    for line in text.splitlines():
        if HEADER_RE.match(line.strip()):
            section = line.strip()
            skipped = section.startswith(SKIP_PREFIXES)
            if not skipped:
                out.append(line)
            continue
        if skipped:
            continue
        stripped = line.strip()
        if stripped.startswith("avatar_path"):
            continue
        if section == "[theme]" and re.match(r'^source\s*=\s*"wallpaper"$', stripped):
            out.append('source = "builtin"')
            continue
        out.append(line.replace(home, "__HOME__"))
    return "\n".join(out).rstrip() + "\n"


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    src, dst = sys.argv[1], sys.argv[2]
    with open(src, encoding="utf-8") as fh:
        text = fh.read()
    result = sanitize(text)
    try:
        import tomllib

        tomllib.loads(result)
    except ImportError:
        pass
    with open(dst, "w", encoding="utf-8") as fh:
        fh.write(result)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
