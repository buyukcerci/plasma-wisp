#!/bin/sh
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Runs realkde.py in its own session bus and a nested KWin with no screen.
# The plasmoid must be built and installed first (its C++ module is used).
#
#   tests/integration/run.sh OUTPUT_DIR
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mkdir -p "${1:-wisp-realkde}" && cd "${1:-wisp-realkde}" && pwd)

# Set before the session bus starts, so services it starts (the activity
# manager) see the nested KWin too.
if [ -z "${WISPTEST_SESSION:-}" ]; then
    export WISPTEST_SESSION=1
    export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-$(mktemp -d)}
    chmod 700 "$XDG_RUNTIME_DIR"
    export XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=KDE
    export KDE_FULL_SESSION=true
    export QT_QPA_PLATFORM=wayland
    export WAYLAND_DISPLAY=wayland-wisptest
    # Let test clients use Plasma's window-management protocols.
    export KWIN_WAYLAND_NO_PERMISSION_CHECKS=1
    export KWIN_COMPOSE=Q
    # No GPU here: Mesa draws in software and hands KWin plain buffers, so
    # the wisp still renders with OpenGL as on a desktop (Qt Quick's own
    # software renderer can't draw the cover's rounded mask).
    export LIBGL_ALWAYS_SOFTWARE=1
    # Qt's threaded render loop stalls here; the basic loop draws.
    export QSG_RENDER_LOOP=basic
    exec dbus-run-session -- "$0" "$out"
fi

# kwin_wayland carries a file capability (to raise its priority) that a
# container may not grant, which stops it from starting; a copy has none.
cp "$(command -v kwin_wayland)" "$XDG_RUNTIME_DIR/kwin_wayland"
"$XDG_RUNTIME_DIR/kwin_wayland" --virtual --no-lockscreen --no-global-shortcuts --width 1920 --height 1080 \
    --socket "$WAYLAND_DISPLAY" >"$out/kwin.log" 2>&1 &
kwin=$!
trap 'kill $kwin 2>/dev/null || true' EXIT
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
