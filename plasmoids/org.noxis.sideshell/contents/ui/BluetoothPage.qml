import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    property bool syncing: false
    property bool adapterAvailable: false
    property var pairedDevices: []
    property string statusText: i18n("Checking…")
    readonly property bool fillsViewport: true
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "LC_ALL=C timeout 3 bluetoothctl show") {
                root.syncing = true
                if (exitCode === 0 && (stdout || "").indexOf("No default controller") === -1 && (stdout || "").trim().length > 0) {
                    root.adapterAvailable = true
                    btSwitch.checked = (stdout || "").indexOf("Powered: yes") !== -1
                    root.statusText = ""
                } else {
                    root.adapterAvailable = false
                    btSwitch.checked = false
                    root.pairedDevices = []
                    root.statusText = i18n("No Bluetooth adapter or service unavailable.")
                }
                root.syncing = false
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl devices Paired") {
                if (!root.adapterAvailable)
                    return
                if (exitCode !== 0) {
                    root.statusText = i18n("Unable to list paired devices.")
                    root.pairedDevices = []
                } else {
                    root.statusText = ""
                    const lines = (stdout || "").split("\n")
                    const devices = []
                    for (let i = 0; i < lines.length; ++i) {
                        const line = lines[i].trim()
                        // Device AA:BB:CC:DD:EE:FF Name…
                        const m = line.match(/^Device\s+([0-9A-Fa-f:]{11,17})\s+(.*)$/)
                        if (m)
                            devices.push({ address: m[1], name: m[2] || m[1] })
                    }
                    root.pairedDevices = devices
                    if (!devices.length)
                        root.statusText = i18n("No paired devices.")
                }
            } else if (cmd.indexOf("bluetoothctl connect ") !== -1
                       || cmd.indexOf("bluetoothctl disconnect ") !== -1) {
                settleTimer.restart()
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

    function connectDevice(address) {
        exec.run("LC_ALL=C timeout 8 bluetoothctl connect " + address)
    }
    function disconnectDevice(address) {
        exec.run("LC_ALL=C timeout 8 bluetoothctl disconnect " + address)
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
        Layout.fillHeight: true
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        Layout.preferredHeight: Kirigami.Units.gridUnit * 14
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        ListView {
            id: deviceView
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            clip: true
            model: root.pairedDevices
            spacing: Kirigami.Units.smallSpacing
            boundsBehavior: Flickable.StopAtBounds

            delegate: RowLayout {
                width: deviceView.width
                spacing: Kirigami.Units.smallSpacing

                required property var modelData

                Kirigami.Icon {
                    source: "network-bluetooth"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Layout.preferredWidth
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: modelData.name
                        color: "white"
                        elide: Text.ElideRight
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: modelData.address
                        color: Qt.rgba(1, 1, 1, 0.45)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.family: "Ubuntu Mono, monospace"
                    }
                }
                PlasmaComponents3.Button {
                    text: i18n("Connect")
                    enabled: root.adapterAvailable && btSwitch.checked
                    onClicked: root.connectDevice(modelData.address)
                }
                PlasmaComponents3.Button {
                    text: i18n("Disconnect")
                    enabled: root.adapterAvailable && btSwitch.checked
                    onClicked: root.disconnectDevice(modelData.address)
                }
            }

            Loader {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                active: deviceView.count === 0
                visible: status === Loader.Ready
                sourceComponent: PlasmaExtras.PlaceholderMessage {
                    iconName: root.adapterAvailable ? "network-bluetooth" : "network-bluetooth-inactive"
                    text: root.statusText.length ? root.statusText : i18n("No paired devices.")
                }
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Use Advanced settings below to pair new Bluetooth devices.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
