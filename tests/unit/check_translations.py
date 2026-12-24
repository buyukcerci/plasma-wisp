#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Checks that every text can be translated, and is.

- No text of the user interface is written past ki18n.
- The template in po/ holds the texts as they are now (po/update.sh).
- Every language there has all of them, with their "%1", "%2"... in place, and
  a description in metadata.json.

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

# What looks like a text for the user and is none: how each begins, by file.
NOT_SHOWN = {
    # Names.
    "events.js": ("Google Meet", "Zoom", "Teams", "Webex", "Jitsi Meet", "Whereby"),
    # What KDE's mail notifier writes, to be recognised.
    "format.js": ("From: %1", "Subject: %1", "In: %1", "New mail arrived", "One new email in", " new emails in"),
    # For the journal.
    "MediaSource.qml": ('"${p.track', "not found", "integration", "own, with"),
    "PlayerWindows.qml": ("${player.identity} (desktop entry",),
    "WispController.qml": ("failed to load",),
}


def strings(text):
    """The string literals of a QML or JavaScript file, each with where it
    starts, and the file with those and the comments blanked out."""
    found, code, i = [], [], 0

    def blank(end):
        code.append(re.sub(r"[^\n]", " ", text[i:end]))
        return end

    while i < len(text):
        c = text[i]
        if c in "\"'`":
            end = i + 1
            while text[end] != c:
                end += 2 if text[end] == "\\" else 1
            found.append((i, text[i + 1:end]))
            i = blank(end + 1)
        elif text.startswith("//", i):
            end = text.find("\n", i)
            i = blank(end if end >= 0 else len(text))
        elif text.startswith("/*", i):
            i = blank(text.index("*/", i) + 2)
        elif c == "/" and re.search(r"(?:[(,=:\[!&|?{};]|\breturn)\s*$", "".join(code[-30:])):
            # A regular expression.
            end, in_set = i + 1, False
            while text[end] != "/" or in_set:
                if text[end] == "\\":
                    end += 1
                elif text[end] in "[]":
                    in_set = text[end] == "["
                end += 1
            i = blank(end + 1)
        else:
            code.append(c)
            i += 1
    return found, "".join(code)


def past_ki18n(text, not_shown=()):
    """The string literals in a file that the user would read as they are,
    each with its line."""
    found, code = strings(text)
    fine = []
    for call in re.finditer(r"\b(?:i18n\w*|console\.\w+)\(", code):
        depth, end = 1, call.end()
        while depth > 0:
            depth += {"(": 1, ")": -1}.get(code[end], 0)
            end += 1
        fine.append(range(call.start(), end))
    for start, literal in found:
        words = re.sub(r"\$\{[^}]*\}", " ", literal)
        shown = re.search(r"(?:^|\s)(?:text|title|label|placeholderText|description)\s*:\s*$", code[:start])
        if any(start in call for call in fine) or literal.startswith(tuple(not_shown)):
            continue
        # A word or more after a "text:", two words, or one with a capital.
        if (shown and re.search(r"[^\W\d_]", words)) or re.search(r"[^\W\d_]{2}[,.;:!?]?\s+[^\W\d_]", words) \
                or re.match(r"[^\W\d_a-z][^\W\d_A-Z]+(?!\S*\.(?:qml|js)$)", words):
            yield text.count("\n", 0, start) + 1, literal


# It finds the kinds there are, and nothing else.
for source, count in (('text: "px"', 1), ('text: page.on ? i18n("On") : "Turned off"', 1), ('model: [i18n("One"), "Two"]', 1),
                      ("x = `${n} files left`;", 1), ('return "Started " + n;', 1), ('text: i18nc("a", "On: %1", f("x y"))', 0),
                      ('console.info("no player");', 0), ('// "Not this"\nname: "video"; r = /"Nor this/', 0),
                      ('import "ConfigGeneral.qml"', 0)):
    if len(list(past_ki18n(source))) != count:
        failures.append(f"this check itself: {source}")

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
    for number, literal in past_ki18n(text, NOT_SHOWN.get(path.name, ())):
        failures.append(f'{path}:{number}: a text that is not translated: "{literal}" (if it is not shown, see NOT_SHOWN)')
    if path.suffix == ".js" and re.search(r"^\.pragma library", text, re.M) and "i18n" in text:
        failures.append(f"{path}: i18n() does not exist in a .pragma library")


def run(*command):
    """What a gettext tool prints. When it fails, that is a failure here too."""
    done = subprocess.run(command, capture_output=True, text=True)
    if done.returncode != 0:
        failures.append(f"{command[0]}: {done.stderr.strip() or 'failed'}")
    return done.stdout


def entries(po):
    """The entries of a .po file, each as what it is of (context, text and
    plural) and its translations, without the places they come from."""
    plain = run("msgcat", "--force-po", "--no-location", "--no-wrap", "--sort-output", po)
    found = re.findall(r'^((?:msgctxt ".*"\n)?msgid ".*"\n(?:msgid_plural ".*"\n)?)((?:msgstr.*(?:\n|$))+)', plain, re.M)
    return [entry for entry in found if entry[0] != 'msgid ""\n']


def places(text):
    """The "%1", "%2"... in a text."""
    return set(re.findall(r"%\d", text))


def misplaced(of, translations):
    """Whether a translation lost, or made up, one of the text's places."""
    wanted = places(of.split("msgid", 1)[1])
    forms = [places(form) for form in translations.splitlines()]
    if "msgid_plural" not in of:
        return forms != [wanted]
    # A form for one or two may write the number as a word.
    return any(form | {"%1"} != wanted | {"%1"} for form in forms) or not any(form == wanted for form in forms)


for of, translations, wrong in (('msgid "%1 of %2"\n', 'msgstr "%2 / %1"', False), ('msgid "%1 of %2"\n', 'msgstr "%1"', True),
                                ('msgctxt "%1 is it"\nmsgid "Now"\n', 'msgstr "Simdi"', False),
                                ('msgid "a day"\nmsgid_plural "%1 days"\n', 'msgstr[0] "bir"\nmsgstr[1] "%1"', False),
                                ('msgid "a day"\nmsgid_plural "%1 days"\n', 'msgstr[0] "bir"\nmsgstr[1] "iki"', True)):
    if misplaced(of, translations) != wrong:
        failures.append(f"this check itself: {of}{translations}")

with tempfile.TemporaryDirectory() as directory:
    current = f"{directory}/current.pot"
    run("po/update.sh", current)
    now = [of for of, _ in entries(current)]
    if [of for of, _ in entries(f"po/{name}.pot")] != now:
        failures.append(f"po/{name}.pot is out of date: run po/update.sh")

    metadata = json.loads(Path("package/metadata.json").read_text())["KPlugin"]
    languages = sorted(path.parent.name for path in Path("po").glob(f"*/{name}.po"))
    if "tr" not in languages:
        failures.append("no Turkish translation")
    for language in languages:
        po = f"po/{language}/{name}.po"
        run("msgfmt", "--check", "--output-file=/dev/null", po)
        # Without the ones still to do (empty or fuzzy) and the old ones. A
        # new language has none, and is a file all the same.
        done = f"{directory}/{language}.po"
        run("msgattrib", "--force-po", "--translated", "--no-fuzzy", "--no-obsolete", "--output-file", done, po)
        translated = dict(entries(done)) if Path(done).exists() else {}
        for of in now:
            what = " ".join(of.split("\n")).strip()
            if of not in translated:
                failures.append(f"{po}: not translated: {what}")
            elif misplaced(of, translated[of]):
                failures.append(f'{po}: not the "%1", "%2"... of the text: {what}')
        if f"Description[{language}]" not in metadata:
            failures.append(f"metadata.json: no Description[{language}]")

print(f"{len(now)} texts, in {', '.join(['en'] + languages)}")
for failure in failures:
    print("FAIL", failure)
sys.exit(1 if failures else 0)
