#!/bin/sh
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Checks that the version is the same everywhere it is written. Run from the
# top of the source tree.

cmake=$(sed -n 's/^project(plasma-wisp VERSION \([^)]*\))$/\1/p' CMakeLists.txt)
metadata=$(sed -n 's/^ *"Version": "\([^"]*\)",*$/\1/p' package/metadata.json)
pkgbuild=$(sed -n 's/^pkgver=//p' packaging/aur/plasma-wisp/PKGBUILD)
srcinfo=$(sed -n 's/^\tpkgver = //p' packaging/aur/plasma-wisp/.SRCINFO)

echo "CMakeLists.txt: $cmake"
echo "package/metadata.json: $metadata"
echo "packaging/aur/plasma-wisp/PKGBUILD: $pkgbuild"
echo "packaging/aur/plasma-wisp/.SRCINFO: $srcinfo"

if [ -z "$cmake" ] || [ "$metadata" != "$cmake" ] || [ "$pkgbuild" != "$cmake" ] || [ "$srcinfo" != "$cmake" ]; then
    echo "The versions differ." >&2
    exit 1
fi
