import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

// Runs remaining noxis-cc-helpers commands (Night Light, wallpaper, theme).
// Sound, Bluetooth, Power, and DND no longer go through this helper.
Item {
    id: root

    signal finished(string cmd, int exitCode, string stdout)

    property int timeoutMs: 8000
    property var _queue: []
    property bool _busy: false
    property string _activeCmd: ""
    // Monotonic token so a late finish from a timed-out job cannot be
    // attributed to a newer run of the same command string.
    property int _activeToken: 0
    property int _tokenSeq: 0
    // Orphaned timed-out sources: map source -> true. We must NOT disconnect
    // an orphan if a newer job re-used the same command string — instead
    // reconnect after the orphan exits.
    property var _orphans: ({})
    // When an orphan of this string is still connected, defer connectSource
    // until the orphan exits (connectSource is a no-op on a live source).
    property bool _awaitingOrphanReconnect: false
    readonly property bool idle: !_busy && _queue.length === 0

    function _abandonOrphanAwait() {
        // Orphan never exited — force-clear so later run() calls are not stuck.
        const cmd = root._activeCmd
        if (!cmd.length)
            return
        awaitWatchdog.stop()
        delete root._orphans[cmd]
        root._awaitingOrphanReconnect = false
        try {
            executable.disconnectSource(cmd)
        } catch (e) { /* already gone */ }
        // Bump token so a late onNewData from the abandoned orphan cannot
        // finish this logical job with a stale exit code.
        root._tokenSeq += 1
        root._activeToken = root._tokenSeq
        watchdog.restart()
        executable.connectSource(cmd)
    }

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            // Timed-out job finally exited.
            if (root._orphans[source] !== undefined) {
                delete root._orphans[source]
                disconnectSource(source)
                // A newer logical job for the same string was waiting — start it now.
                if (root._awaitingOrphanReconnect && source === root._activeCmd) {
                    root._awaitingOrphanReconnect = false
                    awaitWatchdog.stop()
                    watchdog.restart()
                    connectSource(source)
                }
                return
            }
            if (source !== root._activeCmd) {
                disconnectSource(source)
                return
            }
            const token = root._activeToken
            watchdog.stop()
            awaitWatchdog.stop()
            var rawCode = data["exit code"]
            var code = (rawCode === undefined || rawCode === null || isNaN(Number(rawCode)))
                       ? -1
                       : Number(rawCode)
            var out = data["stdout"] || ""
            disconnectSource(source)
            // Only accept if this is still the active token (not superseded).
            if (token !== root._activeToken) {
                root._activeCmd = ""
                root._busy = false
                root._awaitingOrphanReconnect = false
                root._pump()
                return
            }
            root._activeCmd = ""
            root._busy = false
            root._awaitingOrphanReconnect = false
            root.finished(source, code, out)
            root._pump()
        }
    }

    Timer {
        id: watchdog
        interval: root.timeoutMs
        repeat: false
        onTriggered: {
            if (!root._busy)
                return
            // Do not false-124 a job that is only waiting for orphan disconnect.
            if (root._awaitingOrphanReconnect)
                return
            var timedOut = root._activeCmd
            if (!timedOut.length)
                return
            // Mark orphaned so a late onNewData is ignored; leave the DataSource
            // connection up until the process exits. Bump token so a re-queued
            // identical command string is a new logical job.
            root._orphans[timedOut] = true
            root._activeCmd = ""
            root._busy = false
            root._activeToken = 0
            root._awaitingOrphanReconnect = false
            awaitWatchdog.stop()
            root.finished(timedOut, 124, "")
            root._pump()
        }
    }

    // Separate deadline for orphan-await — prevents permanent _busy stall.
    Timer {
        id: awaitWatchdog
        interval: root.timeoutMs
        repeat: false
        onTriggered: {
            if (root._awaitingOrphanReconnect)
                root._abandonOrphanAwait()
        }
    }

    function run(cmd) {
        if (!cmd || !cmd.length)
            return
        // Coalesce: drop duplicate pending identical commands (poll storms).
        for (let i = 0; i < root._queue.length; ++i) {
            if (root._queue[i] === cmd)
                return
        }
        if (root._busy && root._activeCmd === cmd)
            return
        root._queue.push(cmd)
        root._pump()
    }

    function _sourceConnected(source) {
        const list = executable.connectedSources
        for (let i = 0; i < list.length; ++i) {
            if (list[i] === source)
                return true
        }
        return false
    }

    function _pump() {
        if (root._busy || root._queue.length === 0)
            return
        root._busy = true
        root._activeCmd = root._queue.shift()
        root._tokenSeq += 1
        root._activeToken = root._tokenSeq
        root._awaitingOrphanReconnect = false
        // If an orphan of this same string still holds the DataSource connection,
        // connectSource is a no-op. Wait for orphan exit, then reconnect.
        // Stop watchdog while waiting — a mid-await timeout would false-124 and
        // clear await so the orphan exit never reconnects.
        if (root._orphans[root._activeCmd] !== undefined) {
            if (root._sourceConnected(root._activeCmd)) {
                // Wait for orphan exit, then reconnect — do not false-124 mid-await.
                // awaitWatchdog abandons the wait if the orphan never exits.
                root._awaitingOrphanReconnect = true
                watchdog.stop()
                awaitWatchdog.restart()
                return
            }
            // Orphan flag left but source already gone — clear and connect fresh.
            delete root._orphans[root._activeCmd]
        }
        awaitWatchdog.stop()
        watchdog.restart()
        executable.connectSource(root._activeCmd)
    }

    Component.onDestruction: {
        watchdog.stop()
        awaitWatchdog.stop()
        root._queue = []
        root._orphans = ({})
        root._awaitingOrphanReconnect = false
        const sources = executable.connectedSources.slice()
        for (let i = 0; i < sources.length; ++i)
            executable.disconnectSource(sources[i])
        root._activeCmd = ""
        root._busy = false
        root._activeToken = 0
    }
}
