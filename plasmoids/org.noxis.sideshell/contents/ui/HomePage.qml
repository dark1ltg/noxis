import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.networkmanagement as PlasmaNM

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    property string dndCookie: ""
    property bool dndPending: false
    property var pendingRefreshCmds: []
    property date now: new Date()
    readonly property color accent: "#2ecfff"
    readonly property bool wifiAdministrativelyEnabled:
        !PlasmaNM.Configuration.airplaneModeEnabled
        && wifiDevices.wirelessDeviceAvailable
        && wifiEnabled.wirelessHwEnabled

    // Same PlasmaNM stack as NetworkPage so Home Wi‑Fi cannot fight airplane mode
    // or drift from the Network page via nmcli.
    PlasmaNM.Handler {
        id: wifiHandler
    }
    PlasmaNM.EnabledConnections {
        id: wifiEnabled
        onWirelessEnabledChanged: wifiCard.checked = Qt.binding(() =>
            root.wifiAdministrativelyEnabled && wifiEnabled.wirelessEnabled
        )
    }
    PlasmaNM.AvailableDevices {
        id: wifiDevices
    }

    Connections {
        target: PlasmaNM.Configuration
        function onAirplaneModeEnabledChanged() {
            wifiCard.checked = Qt.binding(() =>
                root.wifiAdministrativelyEnabled && wifiEnabled.wirelessEnabled
            )
        }
    }

    function scheduleStatusCheck(cmd) {
        if (root.pendingRefreshCmds.indexOf(cmd) === -1)
            root.pendingRefreshCmds.push(cmd)
        statusSettleTimer.restart()
    }

    Timer {
        id: statusSettleTimer
        interval: 1200
        repeat: false
        onTriggered: {
            const cmds = root.pendingRefreshCmds.slice()
            root.pendingRefreshCmds = []
            for (let i = 0; i < cmds.length; ++i)
                exec.run(cmds[i])
        }
    }

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "noxis-cc-helpers dnd-on") {
                root.dndCookie = exitCode === 0 ? (stdout || "").trim() : ""
                root.dndPending = false
                exec.run("noxis-cc-helpers dnd-status")
            } else if (cmd.indexOf("noxis-cc-helpers dnd-off") === 0) {
                root.dndCookie = ""
                root.dndPending = false
                exec.run("noxis-cc-helpers dnd-status")
            } else if (cmd === "noxis-cc-helpers dnd-status") {
                if (exitCode === 0) {
                    const on = (stdout || "").trim() === "on"
                    dndCard.checked = on
                    root.dndCookie = on ? "1" : ""
                }
            } else if (cmd === "noxis-cc-helpers night-light-status") {
                if (exitCode === 0)
                    nightLightCard.checked = (stdout || "").trim() === "on"
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl show") {
                if (exitCode === 0 && (stdout || "").indexOf("No default controller") === -1)
                    btCard.checked = (stdout || "").indexOf("Powered: yes") !== -1
                else
                    btCard.checked = false
            }
        }
    }

    function refreshToggles() {
        root.now = new Date()
        wifiCard.checked = root.wifiAdministrativelyEnabled && wifiEnabled.wirelessEnabled
        exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        exec.run("noxis-cc-helpers dnd-status")
        exec.run("noxis-cc-helpers night-light-status")
    }

    Component.onCompleted: if (root.panelActive) refreshToggles()
    onPanelActiveChanged: if (root.panelActive) refreshToggles()
    onVisibleChanged: if (visible && root.panelActive) refreshToggles()

    Timer {
        interval: 1000
        running: root.panelActive && root.visible
        repeat: true
        onTriggered: root.now = new Date()
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9
        radius: 10
        color: Qt.rgba(1, 1, 1, 0.05)
        border.color: Qt.rgba(1, 1, 1, 0.06)
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: 2

            PlasmaComponents3.Label {
                text: i18n("Noxis Control Center")
                color: Qt.rgba(1, 1, 1, 0.45)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Label {
                text: Qt.formatDate(root.now, "MMMM yyyy")
                color: "white"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                font.weight: Font.DemiBold
            }
            PlasmaComponents3.Label {
                text: Qt.formatDate(root.now, Locale.LongFormat)
                color: Qt.rgba(1, 1, 1, 0.75)
            }
            Item { Layout.fillHeight: true }
            PlasmaComponents3.Label {
                text: Qt.formatTime(root.now, "hh:mm:ss")
                color: root.accent
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                font.weight: Font.Medium
            }
        }
    }

    AccordionSection {
        title: i18n("Notifications")
        expanded: true

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: dndCard.checked
                      ? i18n("Do Not Disturb is enabled. Manage history in the system tray.")
                      : i18n("Notifications are managed by the Plasma tray.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Button {
                text: i18n("Notification settings…")
                onClicked: Qt.openUrlExternally("systemsettings://kcm_notifications")
            }
        }
    }

    AccordionSection {
        title: i18n("Quick toggles")
        expanded: true

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            ToggleCard {
                id: dndCard
                text: i18n("Do Not Disturb")
                iconName: "notifications-disabled"
                accent: root.accent
                onToggled: function(checked) {
                    if (root.dndPending) {
                        dndCard.checked = !checked
                        return
                    }
                    root.dndPending = true
                    if (checked) {
                        exec.run("noxis-cc-helpers dnd-on")
                    } else {
                        exec.run("noxis-cc-helpers dnd-off")
                    }
                }
            }
            ToggleCard {
                id: nightLightCard
                text: i18n("Night Light")
                iconName: "redshift-status-on"
                accent: root.accent
                onToggled: function(checked) {
                    exec.run("noxis-cc-helpers night-light " + (checked ? "true" : "false"))
                    root.scheduleStatusCheck("noxis-cc-helpers night-light-status")
                }
            }
            ToggleCard {
                id: wifiCard
                text: i18n("Wi‑Fi")
                iconName: "network-wireless"
                accent: root.accent
                checked: root.wifiAdministrativelyEnabled && wifiEnabled.wirelessEnabled
                enabled: root.wifiAdministrativelyEnabled
                onToggled: function(checked) {
                    wifiHandler.enableWireless(checked)
                }
            }
            ToggleCard {
                id: btCard
                text: i18n("Bluetooth")
                iconName: "network-bluetooth"
                accent: root.accent
                checked: false
                onToggled: function(checked) {
                    exec.run("LC_ALL=C timeout 3 bluetoothctl power " + (checked ? "on" : "off"))
                    root.scheduleStatusCheck("LC_ALL=C timeout 3 bluetoothctl show")
                }
            }
        }
    }
}
