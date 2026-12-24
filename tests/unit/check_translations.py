#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Checks that every text can be translated, and is.

- No text of the user interface is written past ki18n.
- The template in po/ holds the texts as they are now (po/update.sh).
- Every language there has all of them, and a description in metadata.json.

Needs gettext. Run from the top of the source tree.
"""

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

name = "plasma_applet_io.github.buyukcerci.plasmawisp"
failures = []

for path in sorted(Path("package/contents").rglob("*")):
    if path.suffix not in (".qml", ".js"):
        continue
    text = path.read_text()
    for number, line in enumerate(text.splitlines(), 1):
        where = f"{path}:{number}"
        code = line.split("//")[0] if "://" not in line else line
        if re.search(r"\b(qsTr|qsTranslate|QT_TR_NOOP)\b", code):
            failures.append(f"{where}: qsTr() doesn't reach Plasma's translations, use i18n()")
        if re.search(r'\bi18n\w*\("[^"]*"\)\.arg\(', code):
            failures.append(f"{where}: give i18n() its arguments, not arg()")
        if re.search(r'\b(text|title|label|placeholderText|description|name):\s*"[^"]*[A-Za-z]{2}[^"]* [^"]*"', code):
            failures.append(f"{where}: a text that is not translated")
    if path.suffix == ".js" and re.search(r"^\.pragma library", text, re.M) and "i18n" in text:
        failures.append(f"{path}: i18n() does not exist in a .pragma library")


def texts(po):
    """The texts of a .po file, without the places they come from."""
    plain = subprocess.run(["msgcat", "--no-location", "--no-wrap", "--sort-output", po], check=True,
                           capture_output=True, text=True).stdout
    entries = re.findall(r'^((?:msgctxt ".*"\n)?msgid ".*"\n(?:msgid_plural ".*"\n)?)', plain, re.M)
    return [entry for entry in entries if entry != 'msgid ""\n']


with tempfile.TemporaryDirectory() as directory:
    current = f"{directory}/current.pot"
    subprocess.run(["po/update.sh", current], check=True)
    now = texts(current)
    if texts(f"po/{name}.pot") != now:
        failures.append(f"po/{name}.pot is out of date: run po/update.sh")

    metadata = json.loads(Path("package/metadata.json").read_text())["KPlugin"]
    languages = sorted(path.parent.name for path in Path("po").glob(f"*/{name}.po"))
    if "tr" not in languages:
        failures.append("no Turkish translation")
    for language in languages:
        po = f"po/{language}/{name}.po"
        subprocess.run(["msgfmt", "--check", "--output-file=/dev/null", po], check=True)
        # Without the ones still to do (empty or fuzzy) and the old ones.
        done = f"{directory}/{language}.po"
        subprocess.run(["msgattrib", "--translated", "--no-fuzzy", "--no-obsolete", "--output-file", done, po], check=True)
        missing = [entry for entry in now if entry not in texts(done)]
        for entry in missing:
            failures.append(f"{po}: not translated: {' '.join(entry.split(chr(10))).strip()}")
        if f"Description[{language}]" not in metadata:
            failures.append(f"metadata.json: no Description[{language}]")

print(f"{len(now)} texts, in {', '.join(['en'] + languages)}")
for failure in failures:
    print("FAIL", failure)
sys.exit(1 if failures else 0)
