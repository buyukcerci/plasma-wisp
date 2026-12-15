// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

// Small text helpers for the activity rows.

.pragma library

// A byte count in binary units, as Plasma shows them: "512 MiB", "1.2 GiB".
function bytes(count) {
    const units = ["B", "KiB", "MiB", "GiB", "TiB"];
    let value = Math.max(0, Number(count) || 0);
    let unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
        value /= 1024;
        ++unit;
    }
    const decimals = unit === 0 || value >= 100 ? 0 : 1;
    return value.toFixed(decimals) + " " + units[unit];
}

// Time left, rounded the way people say it: "8 s left", "3 min left",
// "1 h 5 min left". Empty when unknown.
function remaining(seconds) {
    if (!(seconds > 0) || !isFinite(seconds)) {
        return "";
    }
    if (seconds < 60) {
        return qsTr("%1 s left").arg(Math.max(1, Math.round(seconds)));
    }
    const minutes = Math.round(seconds / 60);
    if (minutes < 60) {
        return qsTr("%1 min left").arg(minutes);
    }
    return qsTr("%1 h %2 min left").arg(Math.floor(minutes / 60)).arg(minutes % 60);
}

// Rich text (a job's text can hold links, a notification's body line
// breaks) as plain text on one line.
function plain(text) {
    return String(text || "")
        .replace(/<br\s*\/?>|<\/p>/gi, " ")
        .replace(/<[^>]*>/g, "")
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&#39;/g, "'").replace(/&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&")
        .replace(/\s+/g, " ").trim();
}

// "a · b · c", leaving out empty parts.
function joined(parts) {
    return parts.filter(part => part && String(part).length > 0).join(" · ");
}
