// SPDX-License-Identifier: GPL-3.0-or-later
//
// Human-readable formatting for sizes, speeds and ETA.

.pragma library

const UNITS = ["B", "KiB", "MiB", "GiB", "TiB"];

function bytes(n) {
    let value = Number(n) || 0;
    let unit = 0;
    while (value >= 1024 && unit < UNITS.length - 1) {
        value /= 1024;
        unit++;
    }
    return `${value >= 100 || unit === 0 ? Math.round(value) : value.toFixed(1)} ${UNITS[unit]}`;
}

function speed(n) {
    return `${bytes(n)}/s`;
}

function eta(seconds) {
    let s = Number(seconds) || 0;
    if (s >= 8640000 || s <= 0)
        return "∞";
    const days = Math.floor(s / 86400);
    s -= days * 86400;
    const hours = Math.floor(s / 3600);
    s -= hours * 3600;
    const minutes = Math.floor(s / 60);
    if (days > 0)
        return `${days} д ${hours} ч`;
    if (hours > 0)
        return `${hours} ч ${minutes} м`;
    return `${minutes} м`;
}

function percent(progress) {
    return `${((Number(progress) || 0) * 100).toFixed(1)}%`;
}

function stateLabel(state) {
    switch (state) {
    case "downloading":
    case "forcedDL":
    case "metaDL":
    case "forcedMetaDL":
        return "Скачивается";
    case "stalledDL":
        return "Ожидает пиров";
    case "uploading":
    case "forcedUP":
        return "Раздаётся";
    case "stalledUP":
        return "Раздаётся";
    case "pausedDL":
    case "stoppedDL":
        return "Пауза";
    case "pausedUP":
    case "stoppedUP":
        return "Завершён";
    case "queuedDL":
    case "queuedUP":
        return "В очереди";
    case "checkingDL":
    case "checkingUP":
    case "checkingResumeData":
        return "Проверка";
    case "allocating":
        return "Выделение места";
    case "moving":
        return "Перемещение";
    case "error":
    case "missingFiles":
        return "Ошибка";
    default:
        return "Неизвестно";
    }
}
