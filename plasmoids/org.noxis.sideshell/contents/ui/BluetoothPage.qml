import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    property bool syncing: false
    property bool adapterAvailable: false
    property string devicesText: i18n("Checking…")
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "LC_ALL=C timeout 3 bluetoothctl show") {
                root.syncing = true
                if (exitCode === 0 && (stdout || "").indexOf("No default controller") === -1 && (stdout || "").trim().length > 0) {
                    root.adapterAvailable = true
                    btSwitch.checked = (stdout || "").indexOf("Powered: yes") !== -1
                } else {
                    root.adapterAvailable = false
                    btSwitch.checked = false
                    root.devicesText = i18n("No Bluetooth adapter or service unavailable.")
                }
                root.syncing = false
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl devices Paired") {
                if (!root.adapterAvailable)
                    return
                if (exitCode !== 0) {
                    root.devicesText = i18n("Unable to list paired devices.")
                } else {
                    const out = (stdout || "").trim()
                    root.devicesText = out.length ? out : i18n("No paired devices.")
                }
            }
        }
    }

    Timer {
        id: settleTimer
        interval: 1200
        repeat: false
        onTriggered: root.refresh()
    }

    function refresh() {
        exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        exec.run("LC_ALL=C timeout 3 bluetoothctl devices Paired")
    }

    Component.onCompleted: if (root.panelActive) refresh()
    onPanelActiveChanged: if (root.panelActive) refresh()
    onVisibleChanged: if (visible && root.panelActive) refresh()

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents3.Switch {
            id: btSwitch
            checked: false
            enabled: root.adapterAvailable
            onToggled: {
                if (!root.syncing) {
                    exec.run("LC_ALL=C timeout 3 bluetoothctl power " + (checked ? "on" : "off"))
                    settleTimer.restart()
                }
            }
        }
        PlasmaComponents3.Label {
            text: i18n("Bluetooth adapter")
            color: "white"
            Layout.fillWidth: true
        }
        PlasmaComponents3.Button {
            text: i18n("Refresh")
            onClicked: root.refresh()
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Paired devices")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10
        Layout.minimumHeight: Kirigami.Units.gridUnit * 7
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        Flickable {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            contentWidth: width
            contentHeight: devLabel.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            PlasmaComponents3.Label {
                id: devLabel
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.devicesText
                color: "white"
                opacity: 0.85
                font.family: "Ubuntu Mono"
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Use Advanced settings below to pair or connect new Bluetooth devices.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
