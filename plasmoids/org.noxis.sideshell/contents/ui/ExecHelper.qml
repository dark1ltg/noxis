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
    property var _orphans: ({})
    readonly property bool idle: !_busy && _queue.length === 0

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            // Timed-out jobs stay in _orphans until their process finally exits.
            if (root._orphans[source] !== undefined) {
                delete root._orphans[source]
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
            var token = root._activeToken
            if (!timedOut.length)
                return
            // Mark orphaned so a late onNewData is ignored; bump token so a
            // re-queued identical command string is a new logical job.
            root._orphans[timedOut] = token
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
        // disconnecting again is fine; connectSource re-attaches when needed.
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
