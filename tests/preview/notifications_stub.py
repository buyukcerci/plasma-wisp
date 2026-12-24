# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Stand-in for Plasma's org.kde.notificationmanager QML module, for the
preview only: the parts the wisp uses (Notifications, Server, Settings and
the Job objects behind a job's jobDetails role).

Every Notifications model shows the rows of one shared Store, filtered the
way Plasma's model filters them (jobs or notifications, urgency, added
during Do Not Disturb). The preview adds and changes rows through the Store.
"""

from enum import IntEnum

from PySide6.QtCore import (Property, QAbstractListModel, QByteArray, QDateTime, QEnum, QModelIndex,
                            QObject, Qt, QTimer, QUrl, Signal, Slot)
from PySide6.QtQml import qmlRegisterSingletonInstance, qmlRegisterType

URI = "org.kde.notificationmanager"

NOTIFICATION, JOB = 1, 2
LOW, NORMAL, CRITICAL = 1, 2, 4
STOPPED, RUNNING, SUSPENDED = 0, 1, 2


class Job(QObject):
    """Plasma's NotificationManager::Job: the details of one job. Calls to
    suspend(), resume() and kill() are recorded in log and change the job's
    state the way a real job would."""

    changed = Signal()

    def __init__(self, store, **values):
        super().__init__()
        self.store = store
        self.row = None
        self.values = {
            "summary": "", "text": "", "state": RUNNING, "percentage": 0, "speed": 0.0,
            "processedBytes": 0.0, "totalBytes": 0.0, "totalFiles": 0,
            "destUrl": QUrl(), "effectiveDestUrl": QUrl(),
        }
        self.values.update(values)
        self.log = []

    def set(self, **values):
        self.values.update(values)
        self.changed.emit()

    def _prop(name, kind, notify=changed):
        return Property(kind, lambda self: self.values[name], notify=notify)

    summary = _prop("summary", str)
    text = _prop("text", str)
    state = _prop("state", int)
    percentage = _prop("percentage", int)
    speed = _prop("speed", float)
    processedBytes = _prop("processedBytes", float)
    totalBytes = _prop("totalBytes", float)
    totalFiles = _prop("totalFiles", int)
    destUrl = _prop("destUrl", QUrl)
    effectiveDestUrl = _prop("effectiveDestUrl", QUrl)

    def _state(self, state):
        self.set(state=state)
        self.store.update(self.row, jobState=state)

    @Slot()
    def suspend(self):
        self.log.append("suspend")
        self._state(SUSPENDED)

    @Slot()
    def resume(self):
        self.log.append("resume")
        self._state(RUNNING)

    @Slot()
    def kill(self):
        # Plasma drops a job the user cancelled from its model, without
        # notice.
        self.log.append("kill")
        self.store.remove(self.row)


class Store(QObject):
    """The notifications and jobs the stand-in server holds."""

    rowsChanged = Signal()
    settingsChanged = Signal()
    lastReadChanged = Signal()

    def __init__(self):
        super().__init__()
        # When Plasma's notification history was last looked at.
        self.last_read = QDateTime.currentDateTime()
        # Plasma's setting "Show low priority notifications", on by default.
        self.low_priority_popups = True
        self.rows = []
        self.next_id = 1
        self.inhibited = False
        # (notification id, action) for each action the wisp invoked.
        self.invoked = []

    def notify(self, summary, app="Test", urgency=NORMAL, age_ms=0, body="", icon="", app_icon="",
               desktop_entry="", notify_rc="", origin="", category="", default_action=False, actions=()):
        row = self._row(NOTIFICATION, summary=summary, applicationName=app, urgency=urgency,
                        created=QDateTime.currentDateTime().addMSecs(-age_ms), body=body, iconName=icon,
                        applicationIconName=app_icon, desktopEntry=desktop_entry, notifyRcName=notify_rc,
                        originName=origin, category=category, hasDefaultAction=default_action, actionNames=list(actions))
        self.rows.append(row)
        self.rowsChanged.emit()
        return row

    def add_job(self, app="Dolphin", desktop_entry="org.kde.dolphin", **job_values):
        job = Job(self, **job_values)
        row = self._row(JOB, summary=job.values["summary"], applicationName=app, desktopEntry=desktop_entry,
                        jobState=job.values["state"], percentage=job.values["percentage"],
                        suspendable=True, killable=True, jobDetails=job)
        job.row = row
        self.rows.append(row)
        self.rowsChanged.emit()
        return job

    def update(self, row, **values):
        row.update(values)
        job = row.get("jobDetails")
        if job is not None and "percentage" in values:
            job.set(percentage=values["percentage"])
        self.rowsChanged.emit()

    def remove(self, row):
        self.rows.remove(row)
        self.rowsChanged.emit()

    def expire(self, row):
        """The popup is gone; Plasma keeps the notification in its history."""
        self.update(row, expired=True)

    def read_history(self):
        """Plasma's notification history was opened and closed again."""
        self.last_read = QDateTime.currentDateTime()
        self.lastReadChanged.emit()

    def _row(self, kind, **values):
        row = {
            "notificationId": self.next_id, "type": kind, "summary": "", "applicationName": "",
            "desktopEntry": "", "urgency": NORMAL, "created": QDateTime.currentDateTime(),
            "addedDuringInhibition": self.inhibited, "jobState": STOPPED, "percentage": 0,
            "jobError": 0, "suspendable": False, "killable": False, "jobDetails": None,
            "body": "", "iconName": "", "applicationIconName": "", "notifyRcName": "", "category": "",
            "hasDefaultAction": False, "actionNames": [], "originName": "", "expired": False,
        }
        row.update(values)
        # Plasma marks all but critical notifications that come in under Do
        # Not Disturb.
        row["addedDuringInhibition"] = self.inhibited and row["urgency"] != CRITICAL
        self.next_id += 1
        return row


store = Store()


def _setting(name, kind, default, notify):
    def getter(self):
        return self._values.get(name, default)

    def setter(self, value):
        if self._values.get(name, default) != value:
            self._values[name] = value
            self.settingsChanged.emit()
            self.refilter()

    return Property(kind, getter, setter, notify=notify)


class Notifications(QAbstractListModel):
    """NotificationManager::Notifications, the filtered model."""

    class Roles(IntEnum):
        IdRole = Qt.UserRole + 1
        SummaryRole = 0  # Qt::DisplayRole
        ApplicationNameRole = Qt.UserRole + 2
        DesktopEntryRole = Qt.UserRole + 3
        CreatedRole = Qt.UserRole + 4
        TypeRole = Qt.UserRole + 5
        UrgencyRole = Qt.UserRole + 6
        JobStateRole = Qt.UserRole + 7
        PercentageRole = Qt.UserRole + 8
        JobErrorRole = Qt.UserRole + 9
        SuspendableRole = Qt.UserRole + 10
        KillableRole = Qt.UserRole + 11
        JobDetailsRole = Qt.UserRole + 12
        BodyRole = Qt.UserRole + 13
        IconNameRole = Qt.UserRole + 14
        ApplicationIconNameRole = Qt.UserRole + 15
        NotifyRcNameRole = Qt.UserRole + 16
        CategoryRole = Qt.UserRole + 17
        HasDefaultActionRole = Qt.UserRole + 18
        ActionNamesRole = Qt.UserRole + 19
        OriginNameRole = Qt.UserRole + 20

    class JobState(IntEnum):
        JobStateStopped = STOPPED
        JobStateRunning = RUNNING
        JobStateSuspended = SUSPENDED

    class Urgency(IntEnum):
        LowUrgency = LOW
        NormalUrgency = NORMAL
        CriticalUrgency = CRITICAL

    class InvokeBehavior(IntEnum):
        # "None" is a keyword in Python; QML reads it by value.
        NoBehavior = 0
        Close = 1

    class GroupMode(IntEnum):
        GroupDisabled = 0
        GroupApplicationsTree = 1
        GroupApplicationsFlat = 2

    # QEnum finds an enum by its name in the class being made, so one call
    # per enum, not a loop.
    QEnum(Roles)
    QEnum(JobState)
    QEnum(Urgency)
    QEnum(GroupMode)
    QEnum(InvokeBehavior)

    settingsChanged = Signal()
    lastReadChanged = Signal()
    # One for all models, as in Plasma.
    lastRead = Property(QDateTime, lambda self: store.last_read, notify=lastReadChanged)

    NAMES = {
        Roles.IdRole: "notificationId", Roles.SummaryRole: "summary",
        Roles.ApplicationNameRole: "applicationName", Roles.DesktopEntryRole: "desktopEntry",
        Roles.CreatedRole: "created", Roles.TypeRole: "type", Roles.UrgencyRole: "urgency",
        Roles.JobStateRole: "jobState", Roles.PercentageRole: "percentage", Roles.JobErrorRole: "jobError",
        Roles.SuspendableRole: "suspendable", Roles.KillableRole: "killable",
        Roles.JobDetailsRole: "jobDetails", Roles.BodyRole: "body", Roles.IconNameRole: "iconName",
        Roles.ApplicationIconNameRole: "applicationIconName", Roles.NotifyRcNameRole: "notifyRcName",
        Roles.CategoryRole: "category", Roles.HasDefaultActionRole: "hasDefaultAction",
        Roles.ActionNamesRole: "actionNames", Roles.OriginNameRole: "originName",
    }

    def __init__(self, parent=None):
        super().__init__(parent)
        self._values = {}
        self.shown = []
        # Plasma's model is empty right after it is made, too: it fills once
        # control is back in the event loop.
        self.filled = False
        store.rowsChanged.connect(self.refilter)
        store.lastReadChanged.connect(self.lastReadChanged)
        QTimer.singleShot(0, self.fill)

    def fill(self):
        self.filled = True
        self.refilter()

    showNotifications = _setting("showNotifications", bool, True, settingsChanged)
    showJobs = _setting("showJobs", bool, False, settingsChanged)
    showExpired = _setting("showExpired", bool, False, settingsChanged)
    showDismissed = _setting("showDismissed", bool, False, settingsChanged)
    showAddedDuringInhibition = _setting("showAddedDuringInhibition", bool, True, settingsChanged)
    groupMode = _setting("groupMode", int, 0, settingsChanged)
    urgencies = _setting("urgencies", int, LOW | NORMAL | CRITICAL, settingsChanged)
    blacklistedDesktopEntries = _setting("blacklistedDesktopEntries", list, [], settingsChanged)
    blacklistedNotifyRcNames = _setting("blacklistedNotifyRcNames", list, [], settingsChanged)
    whitelistedDesktopEntries = _setting("whitelistedDesktopEntries", list, [], settingsChanged)
    whitelistedNotifyRcNames = _setting("whitelistedNotifyRcNames", list, [], settingsChanged)

    def _accepts(self, row):
        if row["type"] == JOB:
            return self.showJobs
        if not self.showNotifications or (row["expired"] and not self.showExpired):
            return False
        # Under Do Not Disturb the popups' urgencies leave out all but
        # critical ones; the ones that came in during it stay out after it
        # ends too (showAddedDuringInhibition).
        if row["addedDuringInhibition"] and not self.showAddedDuringInhibition:
            return False
        return bool(row["urgency"] & self.urgencies)

    def refilter(self):
        if not getattr(self, "filled", False):
            return
        wanted = [row for row in store.rows if self._accepts(row)]
        # Rows that went away, then rows that came, then changes.
        for i in reversed(range(len(self.shown))):
            if not any(row is self.shown[i] for row in wanted):
                self.beginRemoveRows(QModelIndex(), i, i)
                del self.shown[i]
                self.endRemoveRows()
        for row in wanted:
            if not any(row is shown for shown in self.shown):
                at = len(self.shown)
                self.beginInsertRows(QModelIndex(), at, at)
                self.shown.append(row)
                self.endInsertRows()
        if self.shown:
            self.dataChanged.emit(self.index(0, 0), self.index(len(self.shown) - 1, 0))

    @Slot(QModelIndex, int)
    def invokeDefaultAction(self, index, behavior=0):
        row = self.shown[index.row()]
        store.invoked.append((row["notificationId"], "default"))

    @Slot(QModelIndex, str, int)
    def invokeAction(self, index, action, behavior=0):
        row = self.shown[index.row()]
        store.invoked.append((row["notificationId"], action))

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self.shown)

    def roleNames(self):
        return {int(role): QByteArray(name.encode()) for role, name in self.NAMES.items()}

    def data(self, index, role=Qt.DisplayRole):
        if not index.isValid() or index.row() >= len(self.shown):
            return None
        name = self.NAMES.get(role)
        return self.shown[index.row()].get(name) if name else None


class Server(QObject):
    """NotificationManager::Server: valid once plasmashell's notification
    server runs; inhibited under Do Not Disturb."""

    changed = Signal()

    def __init__(self):
        super().__init__()
        self._valid = False

    def _set_valid(self, value):
        self._valid = value
        self.changed.emit()

    def _set_inhibited(self, value):
        store.inhibited = value
        self.changed.emit()

    valid = Property(bool, lambda self: self._valid, _set_valid, notify=changed)
    inhibited = Property(bool, lambda self: store.inhibited, _set_inhibited, notify=changed)


class Settings(QObject):
    """NotificationManager::Settings, with Plasma's defaults."""

    changed = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        store.settingsChanged.connect(self.changed)

    def _const(value, kind, notify=changed):
        return Property(kind, lambda self: value, notify=notify)

    popupBlacklistedApplications = _const([], list)
    popupBlacklistedServices = _const([], list)
    doNotDisturbPopupWhitelistedApplications = _const([], list)
    doNotDisturbPopupWhitelistedServices = _const([], list)
    criticalPopupsInDoNotDisturbMode = _const(True, bool)
    lowPriorityPopups = Property(bool, lambda self: store.low_priority_popups, notify=changed)


server = Server()


def register():
    qmlRegisterType(Notifications, URI, 1, 0, "Notifications")
    qmlRegisterType(Settings, URI, 1, 0, "Settings")
    qmlRegisterSingletonInstance(Server, URI, 1, 0, "Server", server)
