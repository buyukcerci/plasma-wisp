// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the private module's ProcessInfo, for the preview only: the
// process tree is whatever the preview puts in parents ({ pid: ppid }).
pragma Singleton
import QtQml
QtObject {
    property var parents: ({})
    function parentPid(pid) { return parents[pid] || 0; }
    function name(pid) { return pid > 0 ? "process" + pid : ""; }
}
