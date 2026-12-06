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
    property string actionError: ""
    property int connectedRefreshGen: 0
    property int btRetryCount: 0
    property bool btPowerPending: false
    readonly property bool fillsViewport: true
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd.indexOf("bluetoothctl power ") !== -1) {
                root.btPowerPending = false
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl show") {
                if (exitCode === 124) {
                    // Timeout — keep prior adapter state; retry like Home.
                    if (root.btRetryCount < 3) {
                        root.btRetryCount += 1
                        btRetry.restart()
                    } else {
                        root.statusText = i18n("Bluetooth service timed out. Tap Refresh to try again.")
                    }
                    return
                }
                root.btRetryCount = 0
                root.syncing = true
                if (exitCode === 0 && (stdout || "").indexOf("No default controller") === -1 && (stdout || "").trim().length > 0) {
                    root.adapterAvailable = true
                    if (!root.btPowerPending)
                        btSwitch.checked = (stdout || "").indexOf("Powered: yes") !== -1
                    root.statusText = ""
                    // Show recovery must also reload Paired (earlier Paired no-ops while unavailable).
                    exec.run("LC_ALL=C timeout 3 bluetoothctl devices Paired")
                } else {
                    root.adapterAvailable = false
                    if (!root.btPowerPending)
                        btSwitch.checked = false
                    root.pairedDevices = []
                    root.statusText = i18n("No Bluetooth adapter or service unavailable.")
                }
                root.syncing = false
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl devices Paired") {
                if (!root.adapterAvailable)
                    return
                if (exitCode === 124) {
                    // Retry full refresh so Paired is re-queued, not only show.
                    btRetryFull.restart()
                    return
                }
                if (exitCode !== 0) {
                    root.statusText = i18n("Unable to list paired devices.")
                    root.pairedDevices = []
                } else {
                    root.statusText = ""
                    const lines = (stdout || "").split("\n")
                    const devices = []
                    for (let i = 0; i < lines.length; ++i) {
                        const line = lines[i].trim()
                        const m = line.match(/^Device\s+([0-9A-Fa-f:]{11,17})\s+(.*)$/)
                        if (m)
                            devices.push({ address: m[1], name: m[2] || m[1], connected: false })
                    }
                    // Preserve known connected flags when rebuilding from Paired list.
                    for (let j = 0; j < devices.length; ++j) {
                        for (let k = 0; k < root.pairedDevices.length; ++k) {
                            if (root.pairedDevices[k].address === devices[j].address) {
                                devices[j].connected = !!root.pairedDevices[k].connected
                                break
                            }
                        }
                    }
                    root.pairedDevices = devices
                    if (!devices.length)
                        root.statusText = i18n("No paired devices.")
                    else
                        root.scheduleConnectedRefresh()
                }
            } else if (cmd.indexOf("bluetoothctl info ") !== -1) {
                const addrMatch = cmd.match(/bluetoothctl info ([0-9A-Fa-f:]+)/)
                if (!addrMatch)
                    return
                const addr = addrMatch[1]
                // Leave prior connected flag on timeout / hard fail — do not lie.
                if (exitCode !== 0)
                    return
                const connected = (stdout || "").indexOf("Connected: yes") !== -1
                // Replace one entry for ListView refresh. Do NOT call
                // scheduleConnectedRefresh from here (that was the storm).
                const next = []
                let changed = false
                for (let i = 0; i < root.pairedDevices.length; ++i) {
                    const d = root.pairedDevices[i]
                    if (d.address === addr) {
                        if (d.connected !== connected)
                            changed = true
                        next.push({ address: d.address, name: d.name, connected: connected })
                    } else {
                        next.push(d)
                    }
                }
                if (changed)
                    root.pairedDevices = next
            } else if (cmd.indexOf("bluetoothctl connect ") !== -1
                       || cmd.indexOf("bluetoothctl disconnect ") !== -1) {
                if (exitCode !== 0)
                    root.actionError = i18n("Bluetooth command failed (exit %1).", exitCode)
                else
                    root.actionError = ""
                settleTimer.restart()
            } else if (cmd.indexOf("bluetoothctl power ") !== -1) {
                if (exitCode !== 0)
                    root.actionError = i18n("Could not change adapter power.")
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

    Timer {
        id: btRetry
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.panelActive)
                exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        }
    }

    Timer {
        id: btRetryFull
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.panelActive)
                root.refresh()
        }
    }

    Timer {
        id: btPoll
        interval: 8000
        repeat: true
        running: root.panelActive && root.visible
        onTriggered: {
            if (exec.idle)
                root.refresh()
        }
    }

    function refresh() {
        root.btRetryCount = 0
        exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        exec.run("LC_ALL=C timeout 3 bluetoothctl devices Paired")
    }

    function scheduleConnectedRefresh() {
        root.connectedRefreshGen += 1
        const gen = root.connectedRefreshGen
        Qt.callLater(function () {
            if (gen !== root.connectedRefreshGen)
                return
            root.refreshConnectedStates()
        })
    }

    function refreshConnectedStates() {
        for (let i = 0; i < root.pairedDevices.length; ++i) {
            const addr = root.pairedDevices[i].address
            if (/^[0-9A-Fa-f:]+$/.test(addr))
                exec.run("LC_ALL=C timeout 3 bluetoothctl info " + addr)
        }
    }

    function connectDevice(address) {
        if (!/^[0-9A-Fa-f:]+$/.test(address))
            return
        root.actionError = ""
        exec.run("LC_ALL=C timeout 8 bluetoothctl connect " + address)
    }
    function disconnectDevice(address) {
        if (!/^[0-9A-Fa-f:]+$/.test(address))
            return
        root.actionError = ""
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
                if (root.syncing || root.btPowerPending)
                    return
                root.btPowerPending = true
                exec.run("LC_ALL=C timeout 3 bluetoothctl power " + (checked ? "on" : "off"))
                settleTimer.restart()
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
        visible: root.actionError.length > 0
        Layout.fillWidth: true
        text: root.actionError
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                    source: modelData.connected ? "network-bluetooth-activated" : "network-bluetooth"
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
                        text: modelData.connected
                              ? i18n("Connected · %1", modelData.address)
                              : modelData.address
                        color: Qt.rgba(1, 1, 1, 0.45)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.family: "monospace"
                    }
                }
                PlasmaComponents3.Button {
                    text: i18n("Connect")
                    visible: !modelData.connected
                    enabled: root.adapterAvailable && btSwitch.checked
                    onClicked: root.connectDevice(modelData.address)
                }
                PlasmaComponents3.Button {
                    text: i18n("Disconnect")
                    visible: modelData.connected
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
