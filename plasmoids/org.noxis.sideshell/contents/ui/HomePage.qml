import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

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
    property bool dndPending: false
    property bool nightLightPending: false
    property bool btPowerPending: false
    property int btRetryCount: 0
    property var pendingRefreshCmds: []
    property date now: new Date()
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: volumeExec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd.indexOf("pactl get-sink-volume") !== -1) {
                if (exitCode === 124)
                    return
                if (exitCode !== 0) {
                    root.volumeError = i18n("Audio unavailable")
                    return
                }
                root.volumeError = ""
                const m = stdout.match(/(\d+)%/)
                // Ignore polls while a user-driven set is still in flight.
                if (m && !volumeSlider.pressed && root.pendingVolume < 0
                        && !root.volumeSetPending && !volumeTimer.running) {
                    root.volumeSyncing = true
                    volumeSlider.value = Math.min(150, Number(m[1]))
                    root.volumeSyncing = false
                }
            } else if (cmd.indexOf("pactl get-sink-mute") !== -1) {
                if (root.mutePending)
                    return
                if (exitCode === 0) {
                    root.volumeSyncing = true
                    muteBox.checked = stdout.toLowerCase().indexOf("yes") !== -1
                    root.volumeSyncing = false
                } else if (exitCode !== 124) {
                    root.volumeError = i18n("Could not read mute state.")
                }
            } else if (cmd.indexOf("pactl set-sink-volume") !== -1) {
                root.volumeSetPending = false
                if (root.pendingVolume >= 0) {
                    volumeTimer.restart()
                } else if (exitCode === 124) {
                    // Transient timeout — re-read without sticky error.
                    volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-volume @DEFAULT_SINK@")
                } else if (exitCode !== 0) {
                    root.volumeError = i18n("Could not set volume (pactl %1).", exitCode)
                    volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-volume @DEFAULT_SINK@")
                }
            } else if (cmd.indexOf("pactl set-sink-mute") !== -1) {
                root.mutePending = false
                if (exitCode === 124) {
                    volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
                } else if (exitCode !== 0) {
                    root.volumeError = i18n("Could not set mute (pactl %1).", exitCode)
                    volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
                }
            }
        }
    }

    property bool volumeSyncing: false
    property int pendingVolume: -1
    property bool volumeSetPending: false
    property bool mutePending: false
    property string volumeError: ""

    Timer {
        id: volumeTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingVolume >= 0) {
                const v = root.pendingVolume
                root.pendingVolume = -1
                root.volumeSetPending = true
                volumeExec.run("LC_ALL=C timeout 3 pactl set-sink-volume @DEFAULT_SINK@ " + v + "%")
            }
        }
    }

    Timer {
        id: volumePoll
        interval: 2000
        repeat: true
        running: root.panelActive && root.visible
        onTriggered: {
            if (volumeExec.idle && !volumeSlider.pressed
                    && root.pendingVolume < 0 && !root.volumeSetPending && !root.mutePending) {
                volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-volume @DEFAULT_SINK@")
                volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
            }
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
                root.dndPending = false
                if (exitCode !== 0)
                    dndCard.checked = false
                exec.run("noxis-cc-helpers dnd-status")
            } else if (cmd.indexOf("noxis-cc-helpers dnd-off") === 0) {
                root.dndPending = false
                if (exitCode !== 0)
                    dndCard.checked = true
                exec.run("noxis-cc-helpers dnd-status")
            } else if (cmd === "noxis-cc-helpers dnd-status") {
                // Do not clobber an in-flight toggle with a queued status read.
                if (root.dndPending)
                    return
                if (exitCode === 0)
                    dndCard.checked = (stdout || "").trim() === "on"
                else
                    dndCard.checked = false
            } else if (cmd === "noxis-cc-helpers night-light-status") {
                if (root.nightLightPending)
                    return
                // Leave prior checked on transient helper failure.
                if (exitCode === 0)
                    nightLightCard.checked = (stdout || "").trim() === "on"
            } else if (cmd.indexOf("noxis-cc-helpers night-light ") === 0) {
                root.nightLightPending = false
                // Always re-read status so a failed set cannot leave optimistic checked.
                exec.run("noxis-cc-helpers night-light-status")
            } else if (cmd.indexOf("bluetoothctl power ") !== -1) {
                root.btPowerPending = false
            } else if (cmd === "LC_ALL=C timeout 3 bluetoothctl show") {
                if (exitCode === 0 && (stdout || "").indexOf("No default controller") === -1) {
                    root.btRetryCount = 0
                    btCard.enabled = true
                    if (!root.btPowerPending)
                        btCard.checked = (stdout || "").indexOf("Powered: yes") !== -1
                } else if (exitCode === 124) {
                    // Timeout — keep prior enabled state; retry soon (capped).
                    if (root.btRetryCount < 3) {
                        root.btRetryCount += 1
                        btRetry.restart()
                    }
                } else {
                    root.btRetryCount = 0
                    btCard.enabled = false
                    if (!root.btPowerPending)
                        btCard.checked = false
                }
            }
        }
    }

    Timer {
        id: btRetry
        interval: 2500
        repeat: false
        onTriggered: {
            if (root.panelActive && root.visible)
                exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        }
    }

    Timer {
        id: btPoll
        interval: 5000
        repeat: true
        running: root.panelActive && root.visible
        onTriggered: {
            if (exec.idle)
                exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        }
    }

    function refreshToggles() {
        root.now = new Date()
        root.btRetryCount = 0
        volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-volume @DEFAULT_SINK@")
        volumeExec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
        exec.run("LC_ALL=C timeout 3 bluetoothctl show")
        exec.run("noxis-cc-helpers dnd-status")
        exec.run("noxis-cc-helpers night-light-status")
    }

    Component.onCompleted: if (root.panelActive) refreshToggles()
    onPanelActiveChanged: if (root.panelActive) refreshToggles()
    onVisibleChanged: if (visible && root.panelActive) refreshToggles()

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
        PlasmaComponents3.CheckBox {
            id: muteBox
            text: i18n("Mute")
            onToggled: {
                if (!root.volumeSyncing && !root.mutePending) {
                    root.mutePending = true
                    volumeExec.run("LC_ALL=C timeout 3 pactl set-sink-mute @DEFAULT_SINK@ " + (checked ? "1" : "0"))
                }
            }
        }
        PlasmaComponents3.Label {
            visible: root.volumeError.length > 0
            Layout.fillWidth: true
            text: root.volumeError
            color: "#ff9e80"
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        Loader {
            id: homeBrightnessLoader
            Layout.fillWidth: true
            active: root.panelActive
            source: Qt.resolvedUrl("BrightnessControls.qml")
            onLoaded: {
                if (item) {
                    item.accent = root.accent
                    item.showSectionTitle = false
                    item.useDisplayLabels = true
                }
            }
            onStatusChanged: {
                if (status === Loader.Error) {
                    active = false
                    homeBrightnessFallback.active = true
                }
            }
        }
        Loader {
            id: homeBrightnessFallback
            active: false
            Layout.fillWidth: true
            sourceComponent: PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Brightness controls unavailable (powerdevil brightness plugin missing).")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                    if (root.dndPending)
                        return
                    dndCard.checked = checked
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
                    if (root.nightLightPending)
                        return
                    nightLightCard.checked = checked
                    root.nightLightPending = true
                    exec.run("noxis-cc-helpers night-light " + (checked ? "true" : "false"))
                    root.scheduleStatusCheck("noxis-cc-helpers night-light-status")
                }
            }
            // One grid cell: primary Wi-Fi Loader with stacked fallback (never dual-bind).
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 4.2

                Loader {
                    id: wifiLoader
                    anchors.fill: parent
                    active: root.panelActive
                    source: Qt.resolvedUrl("HomeWifiToggle.qml")
                    visible: status !== Loader.Error
                    onLoaded: {
                        if (item && "accentColor" in item)
                            item.accentColor = root.accent
                    }
                    onStatusChanged: {
                        if (status === Loader.Error) {
                            active = false
                            wifiFallback.active = true
                        }
                    }
                }
                Loader {
                    id: wifiFallback
                    anchors.fill: parent
                    active: false
                    sourceComponent: ToggleCard {
                        anchors.fill: parent
                        text: i18n("Wi-Fi")
                        iconName: "network-wireless"
                        accent: root.accent
                        enabled: false
                        checked: false
                    }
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
                    if (!btCard.enabled)
                        return
                    if (root.btPowerPending)
                        return
                    btCard.checked = checked
                    root.btPowerPending = true
                    exec.run("LC_ALL=C timeout 3 bluetoothctl power " + (checked ? "on" : "off"))
                    root.scheduleStatusCheck("LC_ALL=C timeout 3 bluetoothctl show")
                }
            }
        }
    }
}
