import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property string statusText: i18n("Checking…")

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device") {
                root.statusText = stdout.trim().length ? stdout.trim() : i18n("No devices")
            }
        }
    }

    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh()

    function refresh() {
        exec.run("nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device")
    }

    PlasmaComponents3.Label {
        text: i18n("Devices")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)

        PlasmaComponents3.Label {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            wrapMode: Text.WordWrap
            text: root.statusText
            color: "white"
            opacity: 0.8
            font.family: "Ubuntu Mono"
        }
    }

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents3.Button {
            text: i18n("Refresh")
            onClicked: root.refresh()
        }
        PlasmaComponents3.Button {
            text: i18n("Wi‑Fi on")
            onClicked: {
                exec.run("nmcli radio wifi on")
                root.refresh()
            }
        }
        PlasmaComponents3.Button {
            text: i18n("Wi‑Fi off")
            onClicked: {
                exec.run("nmcli radio wifi off")
                root.refresh()
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("NetworkManager via nmcli. Use Advanced for VPN and full connection editor.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
