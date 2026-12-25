// SPDX-License-Identifier: GPL-3.0-or-later
//
// Human-readable formatting for sizes, speeds and ETA.

.pragma library

const UNITS = ["B", "KiB", "MiB", "GiB", "TiB"];
const DECIMAL_UNITS = ["B", "KB", "MB", "GB", "TB"];

function bytes(n, units) {
    const decimal = units === "decimal";
    const list = decimal ? DECIMAL_UNITS : UNITS;
    const base = decimal ? 1000 : 1024;
    let value = Number(n) || 0;
    let unit = 0;
    while (value >= base && unit < list.length - 1) {
        value /= base;
        unit++;
    }
    return `${value >= 100 || unit === 0 ? Math.round(value) : value.toFixed(1)} ${list[unit]}`;
}

function speed(n, units) {
    return `${bytes(n, units)}/s`;
}

function eta(seconds, t) {
    let s = Number(seconds) || 0;
    if (s >= 8640000 || s <= 0)
        return "∞";
    const days = Math.floor(s / 86400);
    s -= days * 86400;
    const hours = Math.floor(s / 3600);
    s -= hours * 3600;
    const minutes = Math.floor(s / 60);
    if (days > 0)
        return t("eta.days", days, hours);
    if (hours > 0)
        return t("eta.hours", hours, minutes);
    return t("eta.minutes", minutes);
}

function percent(progress) {
    return `${((Number(progress) || 0) * 100).toFixed(1)}%`;
}

function stateKey(state) {
    switch (state) {
    case "downloading":
    case "forcedDL":
        return "state.downloading";
    case "metaDL":
    case "forcedMetaDL":
        return "state.meta";
    case "stalledDL":
        return "state.stalled";
    case "uploading":
    case "forcedUP":
    case "stalledUP":
        return "state.uploading";
    case "pausedDL":
    case "stoppedDL":
        return "state.paused";
    case "pausedUP":
    case "stoppedUP":
        return "state.completed";
    case "queuedDL":
    case "queuedUP":
        return "state.queued";
    case "checkingDL":
    case "checkingUP":
    case "checkingResumeData":
        return "state.checking";
    case "allocating":
        return "state.allocating";
    case "moving":
        return "state.moving";
    case "error":
    case "missingFiles":
        return "state.error";
    default:
        return "state.unknown";
    }
}
