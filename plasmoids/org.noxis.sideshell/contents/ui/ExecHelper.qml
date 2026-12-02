import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: root

    signal finished(string cmd, int exitCode, string stdout)

    property int timeoutMs: 8000
    property var _queue: []
    property bool _busy: false
    property string _activeCmd: ""
    readonly property bool idle: !_busy && _queue.length === 0

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            if (source !== root._activeCmd) {
                disconnectSource(source)
                return
            }
            watchdog.stop()
            var rawCode = data["exit code"]
            var code = (rawCode === undefined || rawCode === null || isNaN(Number(rawCode)))
                       ? -1
                       : Number(rawCode)
            var out = data["stdout"] || ""
            disconnectSource(source)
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
            if (timedOut.length)
                executable.disconnectSource(timedOut)
            root._activeCmd = ""
            root._busy = false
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
        watchdog.restart()
        executable.connectSource(root._activeCmd)
    }

    Component.onDestruction: {
        watchdog.stop()
        root._queue = []
        if (root._activeCmd.length)
            executable.disconnectSource(root._activeCmd)
        root._activeCmd = ""
        root._busy = false
    }
}
