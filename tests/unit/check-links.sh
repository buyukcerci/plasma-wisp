#!/bin/sh
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The C++ module may link to Qt and KDE Frameworks, which keep their library
# names (".so.6") for years, but not to Plasma's own libraries. Theirs change
# with some Plasma releases (libPlasma.so.7, .so.8), and then the module, and
# with it the wisp, would not load until it is rebuilt.
#
#   check-links.sh OBJDUMP MODULE
set -eu

libraries=$("$1" -p "$2" | awk '$1 == "NEEDED" { print $2 }')
if [ -z "$libraries" ]; then
    echo "$2: can't tell which libraries it links to" >&2
    exit 1
fi
plasma=$(echo "$libraries" | grep -Ei '^lib(plasma|kwin|kworkspace|taskmanager|notificationmanager|layershell)' || true)
if [ -n "$plasma" ]; then
    echo "$2 links to Plasma:" >&2
    echo "$plasma" >&2
    exit 1
fi
echo "Links to none of Plasma's libraries."
