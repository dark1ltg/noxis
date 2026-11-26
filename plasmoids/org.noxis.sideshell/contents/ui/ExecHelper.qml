import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: root

    signal finished(string cmd, int exitCode, string stdout)

    property var _queue: []
    property bool _busy: false

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var code = data["exit code"]
            var out = data["stdout"] || ""
            disconnectSource(source)
            root._busy = false
            root.finished(source, code, out)
            root._pump()
        }
    }

    function run(cmd) {
        root._queue.push(cmd)
        root._pump()
    }

    function _pump() {
        if (root._busy || root._queue.length === 0)
            return
        root._busy = true
        executable.connectSource(root._queue.shift())
    }
}
