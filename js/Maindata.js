// SPDX-License-Identifier: GPL-3.0-or-later
//
// sync/maindata merge logic. qBittorrent sends full snapshots and partial
// updates; a torrent entry only carries the fields that changed.

.pragma library

function torrentDefaults() {
    return {
        hash: "",
        name: "",
        size: 0,
        progress: 0,
        state: "unknown",
        dlspeed: 0,
        upspeed: 0,
        eta: 8640000,
        num_seeds: 0,
        num_leechs: 0,
        added_on: 0,
        completion_on: 0,
        save_path: "",
        downloaded: 0,
        amount_left: 0
    };
}

// Mutates `map` (hash -> torrent). Returns the torrents touched by this
// payload and the hashes that disappeared.
function apply(map, payload) {
    const changed = [];
    const removed = [];
    const data = (payload && payload.torrents) || {};

    for (const hash of Object.keys(data)) {
        const patch = data[hash] || {};
        const base = map[hash] || torrentDefaults();
        map[hash] = Object.assign({}, base, patch, { hash: hash });
        changed.push(map[hash]);
    }

    for (const hash of (payload && payload.torrents_removed) || []) {
        if (map[hash] !== undefined) {
            delete map[hash];
            removed.push(hash);
        }
    }

    return { changed: changed, removed: removed };
}

function rows(map) {
    return Object.values(map).sort((a, b) => (b.added_on || 0) - (a.added_on || 0)).map(t => Object.assign({}, t));
}

function isBroken(torrent) {
    const state = torrent.state;
    return (state === "error" || state === "missingFiles") && (Number(torrent.progress) || 0) < 1;
}

function filter(rows, mode, query) {
    const needle = String(query || "").toLowerCase();
    return rows.filter(t => {
        if (needle !== "" && !String(t.name).toLowerCase().includes(needle))
            return false;
        if (mode === "broken")
            return isBroken(t);
        if (isBroken(t))
            return mode === "all";
        if (mode === "downloading")
            return t.progress < 1;
        if (mode === "completed")
            return t.progress >= 1;
        return true;
    });
}
