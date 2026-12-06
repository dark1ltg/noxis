import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    property bool panelActive: true
    property bool syncing: false
    property int pendingSinkVolume: -1
    property int pendingSourceVolume: -1
    property string audioError: ""
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (exitCode !== 0) {
                if (cmd.indexOf("pactl get-sink-") !== -1
                        || cmd.indexOf("pactl get-source-") !== -1
                        || cmd.indexOf("pactl set-") !== -1) {
                    root.audioError = i18n("Audio command failed (pactl exited %1).", exitCode)
                    if (cmd.indexOf("pactl set-") !== -1)
                        Qt.callLater(root.refresh)
                }
                return
            }
            if (cmd.indexOf("pactl get-sink-volume") !== -1) {
                root.audioError = ""
                var m = stdout.match(/(\d+)%/)
                if (m && !volumeSlider.pressed) {
                    const vol = Number(m[1])
                    root.syncing = true
                    volumeSlider.to = vol > 100 ? Math.min(150, Math.ceil(vol / 10) * 10) : 100
                    volumeSlider.value = Math.min(vol, volumeSlider.to)
                    root.syncing = false
                }
            } else if (cmd.indexOf("pactl get-sink-mute") !== -1) {
                root.audioError = ""
                root.syncing = true
                muteBox.checked = stdout.toLowerCase().indexOf("yes") !== -1
                root.syncing = false
            } else if (cmd.indexOf("pactl get-source-volume") !== -1) {
                root.audioError = ""
                var m2 = stdout.match(/(\d+)%/)
                if (m2 && !micSlider.pressed) {
                    const mvol = Number(m2[1])
                    root.syncing = true
                    micSlider.to = mvol > 100 ? Math.min(150, Math.ceil(mvol / 10) * 10) : 100
                    micSlider.value = Math.min(mvol, micSlider.to)
                    root.syncing = false
                }
            } else if (cmd.indexOf("pactl get-source-mute") !== -1) {
                root.audioError = ""
                root.syncing = true
                micSwitch.checked = stdout.toLowerCase().indexOf("yes") === -1
                root.syncing = false
            } else if (cmd.indexOf("pactl set-") !== -1) {
                root.audioError = ""
            }
        }
    }

    Timer {
        id: sinkVolTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingSinkVolume >= 0) {
                exec.run("LC_ALL=C pactl set-sink-volume @DEFAULT_SINK@ " + root.pendingSinkVolume + "%")
                root.pendingSinkVolume = -1
            }
        }
    }

    // Prefer a real capture source over a sink monitor when DEFAULT_SOURCE is *.monitor.
    readonly property string micSourceResolve: "s=$(pactl get-default-source 2>/dev/null); case \"$s\" in *.monitor|'') s=$(pactl list short sources 2>/dev/null | awk '$2 !~ /\\.monitor$/ {print $2; exit}');; esac"

    Timer {
        id: sourceVolTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingSourceVolume >= 0) {
                const vol = root.pendingSourceVolume
                root.pendingSourceVolume = -1
                exec.run("LC_ALL=C bash -c '" + root.micSourceResolve + "; [ -n \"$s\" ] && pactl set-source-volume \"$s\" " + vol + "%'")
            }
        }
    }

    Timer {
        id: externalPoll
        interval: 2000
        repeat: true
        running: root.panelActive && root.visible
        onTriggered: {
            if (exec.idle && !volumeSlider.pressed && !micSlider.pressed)
                root.refresh()
        }
    }

    function refresh() {
        exec.run("LC_ALL=C pactl get-sink-volume @DEFAULT_SINK@")
        exec.run("LC_ALL=C pactl get-sink-mute @DEFAULT_SINK@")
        exec.run("LC_ALL=C bash -c '" + root.micSourceResolve + "; [ -n \"$s\" ] && pactl get-source-volume \"$s\"'")
        exec.run("LC_ALL=C bash -c '" + root.micSourceResolve + "; [ -n \"$s\" ] && pactl get-source-mute \"$s\"'")
    }

    Component.onCompleted: if (root.panelActive) refresh()
    onPanelActiveChanged: if (root.panelActive) refresh()
    onVisibleChanged: if (visible && root.panelActive) refresh()

    PlasmaComponents3.Label {
        visible: root.audioError.length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.audioError
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    AccordionSection {
        title: i18n("Output")
        expanded: true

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
                    to: 100
                    value: 0
                    onMoved: {
                        if (!root.syncing) {
                            root.pendingSinkVolume = Math.round(value)
                            sinkVolTimer.restart()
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
                    if (!root.syncing)
                        exec.run("LC_ALL=C pactl set-sink-mute @DEFAULT_SINK@ " + (checked ? "1" : "0"))
                }
            }
        }
    }

    AccordionSection {
        title: i18n("Input")
        expanded: true

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Uses the default capture source (skips sink monitors). Pick a specific mic in Advanced.")
                color: Qt.rgba(1, 1, 1, 0.45)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }

            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Switch {
                    id: micSwitch
                    checked: false
                    onToggled: {
                        if (!root.syncing)
                            exec.run("LC_ALL=C bash -c '" + root.micSourceResolve + "; [ -n \"$s\" ] && pactl set-source-mute \"$s\" " + (checked ? "0" : "1") + "'")
                    }
                }
                PlasmaComponents3.Label { text: i18n("Microphone"); color: "white" }
            }

            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    text: i18n("Input volume")
                    color: "white"
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                }
                PlasmaComponents3.Slider {
                    id: micSlider
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    value: 0
                    onMoved: {
                        if (!root.syncing) {
                            root.pendingSourceVolume = Math.round(value)
                            sourceVolTimer.restart()
                        }
                    }
                }
                PlasmaComponents3.Label {
                    text: Math.round(micSlider.value) + "%"
                    color: root.accent
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Bound to PipeWire / PulseAudio via pactl. Use Advanced for full device settings.")
        color: Qt.rgba(1, 1, 1, 0.4)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
