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
    property bool nightLightPending: false
    property var pendingRefreshCmds: []
    property date now: new Date()
    readonly property color accent: "#2ecfff"
    readonly property bool dndChecked: dndLoader.status === Loader.Ready
                                        && dndLoader.item
                                        && dndLoader.item.checked

    // Night Light is the remaining Home helper path (kwinrc NightColor).
    // Sound, brightness, Bluetooth, and DND use Plasma QML backends.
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
            if (cmd === "noxis-cc-helpers night-light-status") {
                if (root.nightLightPending)
                    return
                // Leave prior checked on transient helper failure.
                if (exitCode === 0)
                    nightLightCard.checked = (stdout || "").trim() === "on"
            } else if (cmd.indexOf("noxis-cc-helpers night-light ") === 0) {
                root.nightLightPending = false
                // Always re-read status so a failed set cannot leave optimistic checked.
                exec.run("noxis-cc-helpers night-light-status")
            }
        }
    }

    function refreshToggles() {
        root.now = new Date()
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

        Loader {
            id: homeSoundLoader
            Layout.fillWidth: true
            active: true
            source: Qt.resolvedUrl("SoundControls.qml")
            onLoaded: {
                if (item) {
                    item.width = Qt.binding(() => homeSoundLoader.width)
                    item.accent = root.accent
                    item.showOutput = true
                    item.showInput = false
                }
            }
            onStatusChanged: {
                if (status === Loader.Error) {
                    active = false
                    homeSoundFallback.active = true
                }
            }
        }
        Loader {
            id: homeSoundFallback
            active: false
            Layout.fillWidth: true
            sourceComponent: PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Volume controls unavailable (plasma-pa QML module missing).")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }

        Loader {
            id: homeBrightnessLoader
            Layout.fillWidth: true
            active: true
            source: Qt.resolvedUrl("BrightnessControls.qml")
            onLoaded: {
                if (item) {
                    item.width = Qt.binding(() => homeBrightnessLoader.width)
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
                text: root.dndChecked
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

            // One grid cell: primary DND Loader with stacked fallback (never dual-bind).
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 4.2

                Loader {
                    id: dndLoader
                    anchors.fill: parent
                    active: true
                    source: Qt.resolvedUrl("HomeDndToggle.qml")
                    visible: status !== Loader.Error
                    onLoaded: {
                        if (item && "accentColor" in item)
                            item.accentColor = root.accent
                    }
                    onStatusChanged: {
                        if (status === Loader.Error) {
                            active = false
                            dndFallback.active = true
                        }
                    }
                }
                Loader {
                    id: dndFallback
                    anchors.fill: parent
                    active: false
                    sourceComponent: ToggleCard {
                        anchors.fill: parent
                        text: i18n("Do Not Disturb")
                        iconName: "notifications-disabled"
                        accent: root.accent
                        enabled: false
                        checked: false
                    }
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
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 4.2

                Loader {
                    id: btLoader
                    anchors.fill: parent
                    active: true
                    source: Qt.resolvedUrl("HomeBluetoothToggle.qml")
                    visible: status !== Loader.Error
                    onLoaded: {
                        if (item && "accentColor" in item)
                            item.accentColor = root.accent
                    }
                    onStatusChanged: {
                        if (status === Loader.Error) {
                            active = false
                            btFallback.active = true
                        }
                    }
                }
                Loader {
                    id: btFallback
                    anchors.fill: parent
                    active: false
                    sourceComponent: ToggleCard {
                        anchors.fill: parent
                        text: i18n("Bluetooth")
                        iconName: "network-bluetooth"
                        accent: root.accent
                        enabled: false
                        checked: false
                    }
                }
            }
        }
    }
}
