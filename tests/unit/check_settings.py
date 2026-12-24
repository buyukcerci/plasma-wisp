#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Checks that the settings are the same everywhere they are written.

A setting is declared in config/main.xml, read as Plasmoid.configuration.<name>
in main.qml and offered as cfg_<name> on the settings page. One missing or
misspelled is only undefined there: QML says nothing, and the setting does
nothing. Run from the top of the source tree.
"""

import json
import re
import sys
import xml.etree.ElementTree as ElementTree
from pathlib import Path

package = Path("package")
failures = []


def compare(what, found, expected):
    for name in sorted(expected - found):
        failures.append(f"{what}: {name} is missing")
    for name in sorted(found - expected):
        failures.append(f"{what}: {name} is not a setting in main.xml")


tree = ElementTree.parse(package / "contents/config/main.xml")
entries = {entry.get("name") for entry in tree.iter("{http://www.kde.org/standards/kcfg/1.0}entry")}
main = (package / "contents/ui/main.qml").read_text()
page = (package / "contents/ui/ConfigGeneral.qml").read_text()
controller = (package / "contents/ui/WispController.qml").read_text()

if not entries:
    failures.append("main.xml: no settings found")
compare("main.qml", set(re.findall(r"\bPlasmoid\.configuration\.(\w+)", main)), entries)
compare("ConfigGeneral.qml", set(re.findall(r"^    property (?:alias|\w+) cfg_(\w+)", page, re.M)), entries)

# Every one goes to a property of the controller by the same name.
declared = set(re.findall(r"^    property \w+ (\w+)", controller, re.M))
for name in sorted(entries):
    if not re.search(rf"^\s+{name}: Plasmoid\.configuration\.{name}$", main, re.M):
        failures.append(f"main.qml: {name} is not passed on as {name}")
    if name not in declared:
        failures.append(f"WispController.qml: no property {name}")

# The oldest Plasma it runs on is written twice.
api = json.loads((package / "metadata.json").read_text())["X-Plasma-API-Minimum-Version"]
cmake = re.search(r'PLASMA_MIN_VERSION "(\d+\.\d+)', Path("CMakeLists.txt").read_text()).group(1)
if api != cmake:
    failures.append(f"Plasma's minimum version: {api} in metadata.json, {cmake} in CMakeLists.txt")

print(f"{len(entries)} settings")
for failure in failures:
    print("FAIL", failure)
sys.exit(1 if failures else 0)
