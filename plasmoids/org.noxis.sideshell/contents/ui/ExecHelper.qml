import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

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
    // an orphan if a newer job re-used the same command string.
    property var _orphans: ({})
    readonly property bool idle: !_busy && _queue.length === 0

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            // Timed-out job finally exited.
            if (root._orphans[source] !== undefined) {
                delete root._orphans[source]
                // Only disconnect if no active job is using this same source string.
                if (source !== root._activeCmd)
                    disconnectSource(source)
                return
            }
            if (source !== root._activeCmd) {
                disconnectSource(source)
                return
            }
            const token = root._activeToken
            watchdog.stop()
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
                root._pump()
                return
            }
            root._activeCmd = ""
            root._busy = false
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
            root.finished(timedOut, 124, "")
            root._pump()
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

    function _pump() {
        if (root._busy || root._queue.length === 0)
            return
        root._busy = true
        root._activeCmd = root._queue.shift()
        root._tokenSeq += 1
        root._activeToken = root._tokenSeq
        watchdog.restart()
        // If an orphan of this same string still holds the DataSource connection,
        // connectSource is a no-op / re-attach; when the orphan exits we must not
        // disconnect while this job is active (see onNewData).
        executable.connectSource(root._activeCmd)
    }

    Component.onDestruction: {
        watchdog.stop()
        root._queue = []
        root._orphans = ({})
        if (root._activeCmd.length)
            executable.disconnectSource(root._activeCmd)
        root._activeCmd = ""
        root._busy = false
        root._activeToken = 0
    }
}
