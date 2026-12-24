#!/bin/sh
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Runs realkde.py in its own session bus and a nested KWin with no screen.
# The plasmoid must be built and installed first (its C++ module is used).
#
#   tests/integration/run.sh OUTPUT_DIR
#
# KWin and the services it starts write settings (a second virtual desktop,
# a pretend screen, shortcuts), so all of it gets a home of its own, thrown
# away at the end: nothing here reads or changes the settings, the session
# bus or the screens of the desktop it is started from.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mkdir -p "${1:-wisp-realkde}" && cd "${1:-wisp-realkde}" && pwd)

# Set before the session bus starts, so services it starts (the activity
# manager) see the nested KWin and the private home too.
if [ -z "${WISPTEST_HOME:-}" ] || [ "${HOME:-}" != "$WISPTEST_HOME/home" ]; then
    # Where Python finds packages installed with "pip install --user".
    PYTHONUSERBASE=$(python3 -m site --user-base)
    export PYTHONUSERBASE

    # A short name: a socket's whole path has to fit in 107 characters.
    WISPTEST_HOME=$(mktemp -d "${TMPDIR:-/tmp}/wisp.XXXXXX")
    export WISPTEST_HOME
    # The bus is gone by then, and what it started goes with it, in a moment:
    # the document portal has something mounted in there until it does, and
    # nothing that is mounted is deleted from.
    cleanup() {
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            rm -rf --one-file-system "$WISPTEST_HOME" 2>/dev/null && return
            sleep 0.3
        done
        echo "Could not delete all of $WISPTEST_HOME" >&2
    }
    trap cleanup EXIT
    trap 'exit 130' HUP INT TERM

    export HOME="$WISPTEST_HOME/home"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_STATE_HOME="$HOME/.local/state"
    export XDG_CACHE_HOME="$HOME/.cache"
    export XDG_RUNTIME_DIR="$WISPTEST_HOME/run"
    # Qt would write to the system's journal, and realkde.py reads what is said.
    export QT_FORCE_STDERR_LOGGING=1
    export TMPDIR="$WISPTEST_HOME/tmp"
    mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$XDG_RUNTIME_DIR" \
        "$TMPDIR"
    chmod 700 "$XDG_RUNTIME_DIR"
    # The desktop this is started from, if any, is none of its business.
    unset DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS KDE_SESSION_UID KDE_SESSION_VERSION SESSION_MANAGER

    export XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=KDE
    export KDE_FULL_SESSION=true
    export QT_QPA_PLATFORM=wayland
    export WAYLAND_DISPLAY=wayland-wisptest
    # Let test clients use Plasma's window-management protocols.
    export KWIN_WAYLAND_NO_PERMISSION_CHECKS=1
    # OpenGL if it can. With no graphics device (a container), KWin draws
    # with QPainter instead, and then no longer asks windows for frames.
    export KWIN_COMPOSE=O2
    # Mesa draws in software, so it goes the same with and without a GPU; the
    # wisp still renders with OpenGL as on a desktop (Qt Quick's own software
    # renderer can't draw the cover's rounded mask).
    export LIBGL_ALWAYS_SOFTWARE=1
    # Qt's threaded render loop stalls here; the basic loop draws.
    export QSG_RENDER_LOOP=basic
    status=0
    dbus-run-session -- "$0" "$out" || status=$?
    exit $status
fi

# kwin_wayland carries a file capability (to raise its priority) that a
# container may not grant, which stops it from starting; a copy has none.
cp "$(command -v kwin_wayland)" "$XDG_RUNTIME_DIR/kwin_wayland"
"$XDG_RUNTIME_DIR/kwin_wayland" --virtual --no-lockscreen --no-global-shortcuts --width 1920 --height 1080 \
    --socket "$WAYLAND_DISPLAY" >"$out/kwin.log" 2>&1 &
kwin=$!
trap 'kill $kwin 2>/dev/null || true; wait $kwin 2>/dev/null || true' EXIT
trap 'exit 130' HUP INT TERM
i=0
until [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; do
    i=$((i + 1))
    if [ $i -gt 100 ] || ! kill -0 $kwin 2>/dev/null; then
        echo "KWin did not start:"; cat "$out/kwin.log"; exit 1
    fi
    sleep 0.1
done
sleep 1

status=0
python3 "$here/realkde.py" "$out" || status=$?
echo "--- KWin's log:"; tail -n 40 "$out/kwin.log"
exit $status
