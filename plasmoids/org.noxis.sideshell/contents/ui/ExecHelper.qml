import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: root

    signal finished(string cmd, int exitCode, string stdout)

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var code = data["exit code"]
            var out = data["stdout"] || ""
            disconnectSource(source)
            root.finished(source, code, out)
        }
    }

    function run(cmd) {
        executable.connectSource(cmd)
    }
}
