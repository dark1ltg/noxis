import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    property string statusText: i18n("Checking…")

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "LC_ALL=C nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device") {
                if (exitCode !== 0)
                    root.statusText = i18n("Unable to query NetworkManager (nmcli exited %1).", exitCode)
                else
                    root.statusText = stdout.trim().length ? stdout.trim() : i18n("No devices")
            }
        }
    }

    Timer {
        id: settleTimer
        interval: 800
        repeat: false
        onTriggered: root.refresh()
    }

    Component.onCompleted: if (root.panelActive) refresh()
    onPanelActiveChanged: if (root.panelActive) refresh()
    onVisibleChanged: if (visible && root.panelActive) refresh()

    function refresh() {
        exec.run("LC_ALL=C nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device")
    }

    PlasmaComponents3.Label {
        text: i18n("Devices")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 11
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        Flickable {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            contentWidth: width
            contentHeight: statusLabel.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            PlasmaComponents3.Label {
                id: statusLabel
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.statusText
                color: "white"
                opacity: 0.85
                font.family: "Ubuntu Mono"
            }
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
                exec.run("LC_ALL=C nmcli radio wifi on")
                settleTimer.restart()
            }
        }
        PlasmaComponents3.Button {
            text: i18n("Wi‑Fi off")
            onClicked: {
                exec.run("LC_ALL=C nmcli radio wifi off")
                settleTimer.restart()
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
