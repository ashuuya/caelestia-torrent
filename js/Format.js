// SPDX-License-Identifier: GPL-3.0-or-later
//
// Human-readable formatting for sizes, speeds and ETA.

.pragma library

const BINARY_UNITS = ["units.b", "units.kib", "units.mib", "units.gib", "units.tib"];
const DECIMAL_UNITS = ["units.b", "units.kb", "units.mb", "units.gb", "units.tb"];

// "system" follows Caelestia Shell's services.dataUnits ("Binary"/"Decimal").
function resolveUnits(units, systemUnits) {
    if (units === "binary" || units === "decimal")
        return units;
    return String(systemUnits).toLowerCase() === "decimal" ? "decimal" : "binary";
}

function bytes(n, units, t) {
    const decimal = units === "decimal";
    const keys = decimal ? DECIMAL_UNITS : BINARY_UNITS;
    const base = decimal ? 1000 : 1024;
    let value = Number(n) || 0;
    let unit = 0;
    while (value >= base && unit < keys.length - 1) {
        value /= base;
        unit++;
    }
    return `${value >= 100 || unit === 0 ? Math.round(value) : value.toFixed(1)} ${t(keys[unit])}`;
}

function speed(n, units, t) {
    return `${bytes(n, units, t)}${t("units.perSecond")}`;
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
