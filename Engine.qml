// SPDX-License-Identifier: GPL-3.0-or-later
//
// Owns the qbittorrent-nox child process: private profile, pre-seeded
// API key, port selection, WebAPI polling and shutdown.

import QtQuick
import Quickshell
import Quickshell.Io
import "js/Ini.js" as Ini
import "js/Maindata.js" as Maindata
import "i18n"

QtObject {
    id: root

    required property Settings settings

    readonly property string home: Quickshell.env("HOME")
    readonly property string engineDir: `${root.home}/.local/share/caelestia-torrent/engine`
    readonly property string confDir: `${root.engineDir}/qBittorrent/config`
    readonly property string dataDir: `${root.engineDir}/data`
    readonly property string confPath: `${root.confDir}/qBittorrent.conf`
    readonly property string engineBin: Quickshell.env("CAELESTIA_TORRENT_ENGINE") || "qbittorrent-nox"

    // stopped | starting | running | no_response | key_rejected | port_conflict | internal_error
    property string status: "stopped"
    property string errorKey: ""
    property var errorArgs: []
    readonly property string error: root.errorKey === "" ? "" : I18n.t(root.errorKey, root.errorArgs[0], root.errorArgs[1])
    property var transfer: ({ dl_info_speed: 0, up_info_speed: 0, dl_rate_limit: 0, up_rate_limit: 0 })
    property int revision: 0
    readonly property int running: root.status === "running" || root.status === "no_response"

    property string apiKey: ""
    property int port: 0

    property bool _initialized: false
    property bool _confAttached: false
    property bool _launched: false
    property bool _quitting: false
    property bool _shutdownDone: false
    property bool _versionInFlight: false
    property bool _syncInFlight: false
    property int _failures: 0
    property var _map: ({})
    property var _seen: ({})

    signal stopped()
    signal torrentCompleted(var torrent)

    readonly property string apiBase: `http://127.0.0.1:${root.port}/api/v2`

    function init() {
        if (root._initialized)
            return;
        root._initialized = true;
        prep.running = true;
    }

    function start() {
        root.init();
    }

    // ---- profile bootstrap -------------------------------------------------

    property Process prep: Process {
        id: prep
        command: ["mkdir", "-p", root.engineDir, root.confDir, root.dataDir]
        onExited: perm.running = true
    }

    property Process perm: Process {
        id: perm
        command: ["chmod", "700", root.engineDir, root.confDir, root.dataDir]
        onExited: {
            root._confAttached = true;
            confFile.path = root.confPath;
            confFile.reload();
        }
    }

    property FileView confFile: FileView {
        id: confFile
        atomicWrites: true
        onLoaded: {
            if (root._confAttached)
                root.readConf(text());
        }
        onLoadFailed: {
            if (root._confAttached)
                root.createConf();
        }
        onSaved: confChmod.running = true
    }

    property Process confChmod: Process {
        id: confChmod
        command: ["chmod", "600", root.confPath]
        onExited: root.launchEngine()
    }

    function readConf() {
        const parsed = Ini.parse(confFile.text());
        const key = parsed["WebUI\\APIKey"] || "";
        const port = Number(parsed["WebUI\\Port"] || 0);
        if (Ini.validApiKey(key) && port > 0) {
            root.apiKey = key;
            root.port = port;
            root.settings.port = port;
            confChmod.running = true;
            return;
        }
        root.createConf();
    }

    function createConf() {
        if (portScan.running)
            return;
        portScan.running = true;
    }

    property Process portScan: Process {
        id: portScan
        command: ["cat", "/proc/net/tcp", "/proc/net/tcp6"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.pickPort(text)
        }
    }

    function pickPort(procNet) {
        if (root.port > 0)
            return;
        const used = {};
        for (const line of String(procNet).split("\n")) {
            const parts = line.trim().split(/\s+/);
            if (parts.length < 4 || parts[3] !== "0A")
                continue;
            const local = parts[1] || "";
            const colon = local.lastIndexOf(":");
            if (colon < 0)
                continue;
            used[parseInt(local.slice(colon + 1), 16)] = true;
        }
        let chosen = 0;
        for (let p = 18473; p < 18473 + 64; p++) {
            if (!used[p]) {
                chosen = p;
                break;
            }
        }
        if (chosen === 0) {
            root.fail("port_conflict", "engine.portConflict");
            return;
        }
        root.port = chosen;
        keygen.running = true;
    }

    property Process keygen: Process {
        id: keygen
        command: ["sh", "-c", "tr -dc 'A-Za-z0-9' </dev/urandom | head -c 28"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.writeConf(text.trim())
        }
    }

    function fallbackKey() {
        const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
        let out = "";
        for (let i = 0; i < 28; i++)
            out += alphabet.charAt(Math.floor(Math.random() * alphabet.length));
        return out;
    }

    function writeConf(secret) {
        let key = String(secret || "");
        if (!/^[A-Za-z0-9]{28}$/.test(key))
            key = root.fallbackKey();
        root.apiKey = `qbt_${key}`;
        confFile.path = root.confPath;
        confFile.setText(Ini.confText(root.port, root.apiKey));
    }

    // ---- engine process ----------------------------------------------------

    property Process engineProcess: Process {
        id: engineProcess
        onExited: (code, exitStatus) => root.engineExited(code)
    }

    function launchEngine() {
        if (root._quitting || root._launched)
            return;
        root._launched = true;
        root.status = "starting";
        root.setError("");
        root._adopted = false;
        // An earlier run can leave the engine alive (crash, kill -9). A second
        // copy would exit at once on the profile lock, so join the live one.
        root.request("GET", "/app/version", null, (status) => {
            if (status === 200)
                root.adopt();
            else
                root.spawnEngine();
        });
    }

    property bool _adopted: false

    function adopt() {
        if (root._quitting)
            return;
        root._adopted = true;
        root.status = "running";
        root.setError("");
        root._failures = 0;
        root.applyPreferences();
        syncTimer.restart();
        transferTimer.restart();
    }

    function spawnEngine() {
        if (root._quitting)
            return;
        const args = ["--profile=" + root.engineDir, "--webui-port=" + root.port, "--confirm-legal-notice"];
        // umask 077 keeps every file qBittorrent writes (including the key) at 0600.
        root.engineProcess.command = ["sh", "-c", "umask 077; exec \"$@\"", "caelestia-torrent-engine", root.engineBin].concat(args);
        const libs = Quickshell.env("CAELESTIA_TORRENT_ENGINE_LIBS");
        if (libs)
            root.engineProcess.environment = { "LD_LIBRARY_PATH": libs };
        root.engineProcess.running = true;
        root.settings.port = root.port;
        root.settings.save();
        versionDeadline = Date.now() + 20000;
        versionPoll.restart();
    }

    property real versionDeadline: 0

    property Timer versionPoll: Timer {
        id: versionPoll
        interval: 500
        repeat: true
        onTriggered: root.checkVersion()
    }

    function checkVersion() {
        if (root._quitting || root._versionInFlight)
            return;
        if (Date.now() > root.versionDeadline) {
            root.fail("internal_error", "engine.noAnswer", root.port);
            versionPoll.stop();
            return;
        }
        root._versionInFlight = true;
        root.request("GET", "/app/version", null, (status, body) => {
            root._versionInFlight = false;
            if (root._quitting)
                return;
            if (status === 200) {
                versionPoll.stop();
                root.status = "running";
                root.setError("");
                root._failures = 0;
                root.applyPreferences();
                syncTimer.restart();
                transferTimer.restart();
                return;
            }
            if (status === 403) {
                versionPoll.stop();
                root.fail("key_rejected", "engine.keyRejected");
            }
        });
    }

    function engineExited(code) {
        root._failures = 0;
        syncTimer.stop();
        transferTimer.stop();
        versionPoll.stop();
        killTimer.stop();
        root.status = "stopped";
        if (root._quitting) {
            root.finishShutdown();
            return;
        }
        // Another instance may hold the engine; if it answers, use it.
        root.request("GET", "/app/version", null, (status) => {
            if (status === 200)
                root.adopt();
            else
                root.setError("engine.exited", code);
        });
    }

    function setError(key, a, b) {
        root.errorKey = key;
        root.errorArgs = key === "" ? [] : [a, b];
    }

    function fail(kind, key, a, b) {
        if (root._quitting)
            return;
        root.status = kind;
        root.setError(key, a, b);
        syncTimer.stop();
        transferTimer.stop();
    }

    function shutdown() {
        if (root._quitting)
            return;
        root._quitting = true;
        // Polling a stopping engine would flip it to no_response and flash
        // "engine.noResponse" while the app is already on its way out.
        syncTimer.stop();
        transferTimer.stop();
        versionPoll.stop();
        pendingTimer.stop();
        root.status = "stopped";
        root.setError("");
        helperProcess.running = false;
        if (root.engineProcess.running) {
            root.engineProcess.signal(15);
            killTimer.start();
        } else {
            root.finishShutdown();
        }
    }

    property Timer killTimer: Timer {
        id: killTimer
        interval: 5000
        onTriggered: {
            if (root.engineProcess.running)
                root.engineProcess.signal(9);
            forceTimer.start();
        }
    }

    property Timer forceTimer: Timer {
        id: forceTimer
        interval: 1500
        onTriggered: root.finishShutdown()
    }

    function finishShutdown() {
        if (root._shutdownDone)
            return;
        root._shutdownDone = true;
        root.status = "stopped";
        root.stopped();
    }

    // ---- polling -----------------------------------------------------------

    property Timer syncTimer: Timer {
        id: syncTimer
        interval: 1000
        repeat: true
        onTriggered: root.fetchSync()
    }

    property Timer transferTimer: Timer {
        id: transferTimer
        interval: 2000
        repeat: true
        onTriggered: root.fetchTransfer()
    }

    // An action (pause, add, remove) is only visible after the next maindata
    // sync, so ask for one right away instead of waiting for the 2 s poll.
    function fetchSyncNow() {
        root.fetchSync();
    }

    function syncFinished() {
        root._syncInFlight = false;
        if (root._syncQueued) {
            root._syncQueued = false;
            root.fetchSync();
        }
    }

    property bool _syncQueued: false

    function fetchSync() {
        if (root._quitting)
            return;
        if (root._syncInFlight) {
            root._syncQueued = true;
            return;
        }
        root._syncInFlight = true;
        root.request("GET", `/sync/maindata?rid=${root.revision}`, null, (status, body) => {
            if (root._quitting)
                return;
            if (status !== 200) {
                root.syncFinished();
                root._failures++;
                if (root._failures >= 3 && root.status === "running") {
                    root.status = "no_response";
                    root.setError("engine.noResponse");
                }
                return;
            }
            root._failures = 0;
            if (root.status === "no_response") {
                root.status = "running";
                root.setError("");
            }
            try {
                root.applySync(JSON.parse(body));
            } catch (e) {
                console.log(`caelestia-torrent: maindata parse error: ${e.message}`);
            }
            root.syncFinished();
        });
    }

    function applySync(payload) {
        if (typeof payload.rid === "number")
            root.revision = payload.rid;
        const touched = Maindata.apply(root._map, payload);
        for (const t of touched.changed) {
            const was = root._seen[t.hash];
            if (was !== undefined && was < 1 && t.progress >= 1)
                root.torrentCompleted(Object.assign({}, t));
            root._seen[t.hash] = t.progress;
        }
        for (const hash of touched.removed)
            delete root._seen[hash];
        root.serverState = payload.server_state ? Object.assign({}, root.serverState, payload.server_state) : root.serverState;
        root.loaded = true;
        root.syncModel();
    }

    property var serverState: ({})

    // False until the first maindata sync lands, so the empty state does not
    // flash while the engine is still starting.
    property bool loaded: false

    function fetchTransfer() {
        if (root._quitting)
            return;
        root.request("GET", "/transfer/info", null, (status, body) => {
            if (root._quitting || status !== 200)
                return;
            try {
                root.transfer = JSON.parse(body);
            } catch (e) {
                console.log(`caelestia-torrent: transfer parse error: ${e.message}`);
            }
        });
    }

    // ---- torrent table -----------------------------------------------------

    property ListModel model: ListModel {
        id: model}

    function rowProps(t) {
        return {
            hash: t.hash,
            name: t.name,
            size: t.size,
            progress: t.progress,
            state: t.state,
            dlspeed: t.dlspeed,
            upspeed: t.upspeed,
            eta: t.eta,
            num_seeds: t.num_seeds,
            num_leechs: t.num_leechs,
            added_on: t.added_on,
            save_path: t.save_path
        };
    }

    function syncModel() {
        const rows = Maindata.rows(root._map);
        for (let i = root.model.count - 1; i >= 0; i--) {
            if (root._map[root.model.get(i).hash] === undefined)
                root.model.remove(i);
        }
        for (let r = 0; r < rows.length; r++) {
            const props = root.rowProps(rows[r]);
            let index = -1;
            for (let i = 0; i < root.model.count; i++) {
                if (root.model.get(i).hash === props.hash) {
                    index = i;
                    break;
                }
            }
            if (index < 0) {
                root.model.insert(Math.min(r, root.model.count), props);
                continue;
            }
            const current = root.model.get(index);
            for (const key of Object.keys(props)) {
                if (current[key] !== props[key])
                    root.model.setProperty(index, key, props[key]);
            }
        }
        root.revisionTick++;
    }

    property int revisionTick: 0

    function torrentByHash(hash) {
        for (let i = 0; i < root.model.count; i++) {
            const t = root.model.get(i);
            if (t.hash === hash)
                return t;
        }
        return null;
    }

    // ---- WebAPI ------------------------------------------------------------

    function request(method, path, body, callback) {
        const xhr = new XMLHttpRequest();
        // One callback per request: a timeout must settle it too, otherwise a
        // stuck request keeps _syncInFlight set and polling stops for good.
        let settled = false;
        const finish = (status, text) => {
            if (settled)
                return;
            settled = true;
            callback(status, text);
        };
        xhr.open(method, root.apiBase + path);
        xhr.setRequestHeader("Authorization", `Bearer ${root.apiKey}`);
        xhr.timeout = 3000;
        if (body !== null && body !== undefined)
            xhr.setRequestHeader("Content-Type", "application/x-www-form-urlencoded");
        xhr.onreadystatechange = () => {
            if (xhr.readyState === XMLHttpRequest.DONE)
                finish(xhr.status, xhr.responseText);
        };
        xhr.ontimeout = () => finish(0, "");
        xhr.onerror = () => finish(0, "");
        xhr.send(body === undefined ? null : body);
    }

    function applyPreferences() {
        root.setSavePath(root.settings.savePath);
        root.setLimits(root.settings.downloadLimit, root.settings.uploadLimit);
    }

    function setSavePath(path) {
        if (!root.running)
            return;
        root.request("POST", "/app/setPreferences", `json=${encodeURIComponent(JSON.stringify({ save_path: path }))}`, () => {});
    }

    function setLimits(downloadBytes, uploadBytes) {
        if (!root.running)
            return;
        root.request("POST", "/transfer/setDownloadLimit", `limit=${Math.max(0, downloadBytes)}`, () => {});
        root.request("POST", "/transfer/setUploadLimit", `limit=${Math.max(0, uploadBytes)}`, () => {});
        root.fetchTransfer();
    }

    // qBittorrent 5.x renamed pause/resume to stop/start; older builds only
    // know the legacy names.
    function torrentAction(hashes, modern, legacy) {
        if (!root.running)
            return;
        const body = `hashes=${encodeURIComponent(hashes)}`;
        root.request("POST", `/torrents/${modern}`, body, (status) => {
            if (status === 404)
                root.request("POST", `/torrents/${legacy}`, body, () => root.fetchSyncNow());
            else
                root.fetchSyncNow();
        });
    }

    function pauseAll() {
        root.torrentAction("all", "stop", "pause");
    }

    function resumeAll() {
        root.torrentAction("all", "start", "resume");
    }

    function pause(hash) {
        root.torrentAction(hash, "stop", "pause");
    }

    function resume(hash) {
        root.torrentAction(hash, "start", "resume");
    }

    // Selects which files of a torrent are downloaded: priority 0 skips a file,
    // 1 downloads it. Multiple ids go as a pipe-separated list.
    function setFilePriority(hash, ids, priority, done) {
        if (!root.running)
            return;
        const list = ids.map(id => Number(id)).join("|");
        root.request("POST", "/torrents/filePrio", `hash=${encodeURIComponent(hash)}&id=${encodeURIComponent(list)}&priority=${priority}`, (status) => {
            if (done)
                done(status);
            root.fetchSyncNow();
        });
    }

    function remove(hash, withFiles) {
        if (root.running)
            root.request("POST", "/torrents/delete", `hashes=${encodeURIComponent(hash)}&deleteFiles=${withFiles ? "true" : "false"}`, () => root.fetchSyncNow());
    }

    // A magnet or URL is added running: a stopped magnet never fetches its
    // metadata, and the file list needs it. _checkPending stops it again as
    // soon as the list is known, before any data is written.
    function addUrls(text) {
        if (!root.running)
            return;
        root.request("POST", "/torrents/add", `urls=${encodeURIComponent(String(text).trim())}`, (status, body) => {
            if (status !== 200) {
                console.log(`caelestia-torrent: add failed with HTTP ${status}`);
                return;
            }
            root._queueChoose(body, root._magnetName(text));
            root.fetchSyncNow();
        });
    }

    // Magnet links carry their display name, so the dialog has a title before
    // the metadata arrives.
    function _magnetName(text) {
        const match = String(text).match(/[?&]dn=([^&]*)/);
        if (!match)
            return "";
        try {
            return decodeURIComponent(match[1].replace(/\+/g, " "));
        } catch (e) {
            return match[1];
        }
    }

    // Uploads .torrent files one at a time through curl. The API key is passed
    // on stdin, never in argv, so it does not show up in the process list.
    // A .torrent picked from disk is added stopped so the file list can be
    // chosen before any data is written.
    function addTorrentFile(path) {
        if (!root.running)
            return;
        root._uploadQueue.push({path: String(path), choose: true});
        root.uploadNext();
    }

    // Opens the file dialog right away (files === null while the metadata is
    // still on its way) and sends the list a second time when it is known.
    signal torrentPending(string hash, string name, var files)

    // The add response names the torrent, so there is no need to diff the
    // model; diffing also broke when the same torrent was re-added.
    function _queueChoose(body, name) {
        try {
            const added = JSON.parse(body).added_torrent_ids || [];
            if (added.length === 0)
                return;
            root._chooseQueue.push({hash: added[0], name: name || ""});
            root._pumpChoose();
        } catch (e) {
            console.log("caelestia-torrent: cannot read the add response");
        }
    }

    property var _chooseQueue: []
    property string _awaitHash: ""
    property string _dialogHash: ""
    property bool _filesInFlight: false
    property bool _pendingChoose: false

    property Timer pendingTimer: Timer {
        interval: 400
        repeat: true
        onTriggered: root._checkPending()
    }

    // One dialog at a time: the next queued torrent waits for chooseFinished.
    function _pumpChoose() {
        if (root._awaitHash !== "" || root._dialogHash !== "" || root._chooseQueue.length === 0)
            return;
        const item = root._chooseQueue.shift();
        root._awaitHash = item.hash;
        root.torrentPending(item.hash, item.name, null);
        pendingTimer.start();
    }

    // Called by the dialog when it is confirmed, cancelled or dismissed.
    function chooseFinished(hash) {
        if (root._awaitHash === hash) {
            root._awaitHash = "";
            pendingTimer.stop();
            root._filesInFlight = false;
        }
        if (root._dialogHash === hash)
            root._dialogHash = "";
        root._pumpChoose();
    }

    function _checkPending() {
        if (root._awaitHash === "" || root._filesInFlight)
            return;
        const hash = root._awaitHash;
        root._filesInFlight = true;
        // The files endpoint is empty until the metadata is in, and asking it
        // directly skips the 1 s sync tick that waiting on size paid.
        root.fetchFiles(hash, files => {
            root._filesInFlight = false;
            if (root._awaitHash !== hash)
                return;
            if (!Array.isArray(files) || files.length === 0)
                return;
            pendingTimer.stop();
            root._awaitHash = "";
            root._dialogHash = hash;
            const t = root.torrentByHash(hash);
            root.torrentAction(hash, "stop", "pause");
            root.torrentPending(hash, t ? t.name : "", files);
        });
    }

    function uploadNext() {
        if (!root.running || uploader.running || root._uploadQueue.length === 0)
            return;
        const item = root._uploadQueue.shift();
        const encodedPath = item.path.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
        root._pendingChoose = item.choose;
        root._uploadConfig = `url = "${root.apiBase}/torrents/add"\nheader = "Authorization: Bearer ${root.apiKey}"\nform = "torrents=@\\"${encodedPath}\\""\n`
            + (item.choose ? 'form = "stopped=true"\n' : "");
        // The previous upload switched stdin off to make curl act on it;
        // it has to be back on before the next run.
        uploader.stdinEnabled = true;
        uploader.running = true;
    }

    property string _uploadConfig: ""
    property var _uploadQueue: []

    property Process uploader: Process {
        id: uploader
        command: ["curl", "-s", "-w", "\\n%{http_code}", "-K", "-"]
        stdinEnabled: true
        // Closing stdin is what makes curl act on -K -; without it curl waits
        // for EOF and the upload never starts.
        onStarted: {
            uploader.write(root._uploadConfig);
            uploader.stdinEnabled = false;
        }
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const split = text.lastIndexOf("\n");
                const body = split >= 0 ? text.substring(0, split) : "";
                const code = (split >= 0 ? text.substring(split + 1) : text).trim();
                if (!code.startsWith("2")) {
                    console.log(`caelestia-torrent: torrent upload failed with HTTP ${code}`);
                } else if (root._pendingChoose) {
                    root._queueChoose(body);
                }
                root.fetchSyncNow();
                root.uploadNext();
            }
        }
    }

    function fetchProperties(hash, callback) {
        root.request("GET", `/torrents/properties?hash=${encodeURIComponent(hash)}`, null, (status, body) => {
            let data = null;
            if (status === 200) {
                try {
                    data = JSON.parse(body);
                } catch (e) {
                    console.log(`caelestia-torrent: properties parse error: ${e.message}`);
                }
            }
            callback(data);
        });
    }

    function fetchFiles(hash, callback) {
        root.request("GET", `/torrents/files?hash=${encodeURIComponent(hash)}`, null, (status, body) => {
            let data = null;
            if (status === 200) {
                try {
                    data = JSON.parse(body);
                } catch (e) {
                    console.log(`caelestia-torrent: files parse error: ${e.message}`);
                }
            }
            callback(Array.isArray(data) ? data : null);
        });
    }

    // ---- tray helper -------------------------------------------------------

    readonly property string helperBin: Quickshell.env("CAELESTIA_TORRENT_TRAY") || `${root.home}/.local/libexec/caelestia-torrent-tray`

    property Process helperProcess: Process {
        id: helperProcess
        command: [root.helperBin, "--parent", String(Quickshell.processId), "--config", Quickshell.shellPath(".")]
        onExited: (code) => {
            if (code !== 0 && root.status !== "stopped")
                console.log(`caelestia-torrent: tray helper exited with ${code}`);
        }
    }

    Component.onCompleted: helperProcess.running = true
}
