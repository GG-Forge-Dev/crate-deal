"""Removes comments from Lua files in place, only for the published zip.

The repository keeps its comments; the release workflow runs this right before
packaging. Line breaks are kept, so an in-game error such as "Core.lua:342"
still points at line 342 of the source. Strings are never touched.

Usage: python3 .github/strip_comments.py file.lua [file.lua ...]
"""

import re
import sys

LONG_OPEN = re.compile(r"\[(=*)\[")


def strip(src):
    out = []
    has_long_string = False
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith("--", i):
            m = LONG_OPEN.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                end = src.find(close, m.end())
                end = n if end < 0 else end + len(close)
                body = src[i:end]
                # Keep the line breaks; a comment on one line becomes a space
                # so the tokens around it never run together.
                out.append("\n" * body.count("\n") if "\n" in body else " ")
                i = end
            else:
                end = src.find("\n", i)
                i = n if end < 0 else end
        elif c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            out.append(src[i:j + 1])
            i = j + 1
        elif c == "[" and LONG_OPEN.match(src, i):
            m = LONG_OPEN.match(src, i)
            close = "]" + m.group(1) + "]"
            end = src.find(close, m.end())
            end = n if end < 0 else end + len(close)
            out.append(src[i:end])
            has_long_string = True
            i = end
        else:
            out.append(c)
            i += 1
    text = "".join(out)
    # Indentation and trailing spaces only matter inside long strings.
    if not has_long_string:
        text = "\n".join(line.strip() for line in text.split("\n"))
    return text


def main(paths):
    for path in paths:
        with open(path, encoding="utf-8") as f:
            src = f.read()
        text = strip(src)
        if text.count("\n") != src.count("\n"):
            sys.exit(f"{path}: line count changed, refusing to write")
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print(f"{path}: {len(src)} -> {len(text)} bytes")


if __name__ == "__main__":
    main(sys.argv[1:])
