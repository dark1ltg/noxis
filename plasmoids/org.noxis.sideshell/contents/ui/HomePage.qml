import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.brightnesscontrolplugin as Brightness

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    property var shell: null
    property var openAdvanced: function (kcmId) {
        if (root.shell && root.shell.openAdvanced)
            root.shell.openAdvanced(kcmId || "")
        else if (kcmId && kcmId.length)
            Qt.openUrlExternally("systemsettings://" + kcmId)
    }
    property string dndCookie: ""
    property bool dndPending: false
    property var pendingRefreshCmds: []
    property date now: new Date()
    readonly property color accent: "#2ecfff"

    Brightness.ScreenBrightnessControl {
        id: screenBrightness
        isSilent: true
    }

    ExecHelper {
        id: volumeExec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd.indexOf("pactl get-sink-volume") !== -1) {
                if (exitCode !== 0) {
                    root.volumeError = i18n("Audio unavailable")
                    return
                }
                root.volumeError = ""
                const m = stdout.match(/(\d+)%/)
                if (m) {
                    root.volumeSyncing = true
                    volumeSlider.value = Math.min(150, Number(m[1]))
                    root.volumeSyncing = false
                }
            } else if (cmd.indexOf("pactl set-sink-volume") !== -1) {
                if (exitCode !== 0)
                    root.volumeError = i18n("Could not set volume (pactl %1).", exitCode)
            }
        }
    }

    property bool volumeSyncing: false
    property int pendingVolume: -1
    property string volumeError: ""

    Timer {
        id: volumeTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingVolume >= 0) {
                volumeExec.run("LC_ALL=C pactl set-sink-volume @DEFAULT_SINK@ " + root.pendingVolume + "%")
                root.pendingVolume = -1
            }
        }
    }

    Timer {
        id: volumePoll
        interval: 2000
        repeat: true
        running: root.panelActive && root.visible
        onTriggered: volumeExec.run("LC_ALL=C pactl get-sink-volume @DEFAULT_SINK@")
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
                if (exitCode !== 0)
                    dndCard.checked = false
                exec.run("noxis-cc-helpers dnd-status")
            } else if (cmd.indexOf("noxis-cc-helpers dnd-off") === 0) {
                root.dndCookie = ""
                root.dndPending = false
                if (exitCode !== 0)
                    dndCard.checked = true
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
            } else if (cmd.indexOf("noxis-cc-helpers night-light ") === 0) {
                if (exitCode !== 0)
                    exec.run("noxis-cc-helpers night-light-status")
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl show") {
                if (exitCode === 0 && (stdout || "").indexOf("No default controller") === -1) {
                    btCard.enabled = true
                    btCard.checked = (stdout || "").indexOf("Powered: yes") !== -1
                } else {
                    btCard.enabled = false
                    btCard.checked = false
                }
            }
        }
    }

    function refreshToggles() {
        root.now = new Date()
        volumeExec.run("LC_ALL=C pactl get-sink-volume @DEFAULT_SINK@")
        exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        exec.run("noxis-cc-helpers dnd-status")
        exec.run("noxis-cc-helpers night-light-status")
    }

    Component.onCompleted: if (root.panelActive) refreshToggles()
    onPanelActiveChanged: if (root.panelActive) refreshToggles()
    onVisibleChanged: if (visible && root.panelActive) refreshToggles()

    // Minute-resolution clock — avoids a 1 Hz wake while the shell is open.
    Timer {
        interval: 30000
        running: root.panelActive && root.visible
        repeat: true
        triggeredOnStart: true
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
                text: Qt.formatTime(root.now, "hh:mm")
                color: root.accent
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                font.weight: Font.Medium
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Label {
                text: i18n("Volume")
                color: "white"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
            }
            PlasmaComponents3.Slider {
                id: volumeSlider
                Layout.fillWidth: true
                from: 0
                to: 150
                value: 0
                onMoved: {
                    if (!root.volumeSyncing) {
                        root.pendingVolume = Math.round(value)
                        volumeTimer.restart()
                    }
                }
            }
            PlasmaComponents3.Label {
                text: Math.round(volumeSlider.value) + "%"
                color: root.accent
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                horizontalAlignment: Text.AlignRight
            }
        }
        PlasmaComponents3.Label {
            visible: root.volumeError.length > 0
            Layout.fillWidth: true
            text: root.volumeError
            color: "#ff9e80"
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            visible: screenBrightness.isBrightnessAvailable && homeBrightRepeater.count > 0

            Repeater {
                id: homeBrightRepeater
                model: screenBrightness.displays
                delegate: RowLayout {
                    required property string displayName
                    required property string label
                    required property int brightness
                    required property int maxBrightness
                    Layout.fillWidth: true
                    PlasmaComponents3.Label {
                        text: i18n("Brightness")
                        color: "white"
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                    }
                    PlasmaComponents3.Slider {
                        Layout.fillWidth: true
                        from: 1
                        to: Math.max(1, maxBrightness)
                        value: Math.min(Math.max(1, brightness), to)
                        onMoved: screenBrightness.setBrightness(displayName, Math.round(value))
                    }
                    PlasmaComponents3.Label {
                        text: maxBrightness > 0 ? Math.round(100 * brightness / maxBrightness) + "%" : "—"
                        color: root.accent
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                        horizontalAlignment: Text.AlignRight
                    }
                }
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
                onClicked: root.openAdvanced("kcm_notifications")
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
                    if (checked)
                        exec.run("noxis-cc-helpers dnd-on")
                    else
                        exec.run("noxis-cc-helpers dnd-off")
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
            Loader {
                id: wifiLoader
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 4.2
                source: Qt.resolvedUrl("HomeWifiToggle.qml")
                onLoaded: {
                    if (item && "accentColor" in item)
                        item.accentColor = root.accent
                }
                onStatusChanged: {
                    if (status === Loader.Error) {
                        source = ""
                        sourceComponent = wifiFallbackComponent
                    }
                }
            }
            Component {
                id: wifiFallbackComponent
                ToggleCard {
                    text: i18n("Wi-Fi")
                    iconName: "network-wireless"
                    accent: root.accent
                    enabled: false
                    checked: false
                }
            }
            ToggleCard {
                id: btCard
                text: i18n("Bluetooth")
                iconName: "network-bluetooth"
                accent: root.accent
                checked: false
                enabled: false
                onToggled: function(checked) {
                    if (!btCard.enabled) {
                        btCard.checked = false
                        return
                    }
                    exec.run("LC_ALL=C timeout 3 bluetoothctl power " + (checked ? "on" : "off"))
                    root.scheduleStatusCheck("LC_ALL=C timeout 3 bluetoothctl show")
                }
            }
        }
    }
}
