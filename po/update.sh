#!/bin/sh
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Collects the texts of the user interface into the template (.pot) and
# brings every translation (<language>/*.po) up to date with it. New and
# changed texts are then empty or marked fuzzy in the .po files. Needs
# gettext.
#
# With a file name, only writes the template there.
#
# To add a language: mkdir po/<language>, run
#   msginit -l <language> -i po/<name>.pot -o po/<language>/<name>.po
# translate, and add Description[<language>] to package/metadata.json.

set -eu
cd "$(dirname "$0")/.."

name=plasma_applet_io.github.buyukcerci.plasmawisp
template=${1:-po/$name.pot}

# i18nd*() are left out on purpose: their texts are other catalogs'.
find package/contents -name '*.qml' -o -name '*.js' | LC_ALL=C sort | xgettext --files-from=- --output="$template" \
    --language=JavaScript --from-code=UTF-8 --no-wrap --add-comments=i18n: --sort-by-file \
    --package-name=plasma-wisp --copyright-holder="Plasma Wisp contributors" \
    --msgid-bugs-address=https://github.com/buyukcerci/plasma-wisp/issues \
    --keyword --keyword=i18n:1 --keyword=i18nc:1c,2 --keyword=i18np:1,2 --keyword=i18ncp:1c,2,3
# "%1" is ki18n's placeholder; xgettext takes some for JavaScript's.
sed -i '/^#, javascript-format$/d' "$template"

if [ $# -eq 0 ]; then
    for po in po/*/"$name.po"; do
        if [ -e "$po" ]; then
            msgmerge --quiet --update --backup=none --no-wrap --sort-by-file "$po" "$template"
        fi
    done
fi
