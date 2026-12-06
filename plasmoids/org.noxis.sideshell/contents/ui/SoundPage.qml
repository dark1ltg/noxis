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
    property bool sinkVolumeSetPending: false
    property bool sourceVolumeSetPending: false
    property bool mutePending: false
    property bool micMutePending: false
    property string audioError: ""
    readonly property color accent: "#2ecfff"
    // Always allow PipeWire/Pulse boost headroom (matches Home).
    readonly property int volumeMax: 150

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (exitCode !== 0) {
                const isGet = cmd.indexOf("pactl get-sink-") !== -1 || cmd.indexOf("mic-get-") !== -1
                const isSet = cmd.indexOf("pactl set-") !== -1 || cmd.indexOf("mic-set-") !== -1
                // Get and set timeouts (124) are transient — do not sticky-error the UI.
                if (exitCode === 124 && (isGet || isSet)) {
                    if (isSet && cmd.indexOf("set-sink-volume") !== -1) {
                        root.sinkVolumeSetPending = false
                        if (root.pendingSinkVolume >= 0)
                            sinkVolTimer.restart()
                        else
                            exec.run("LC_ALL=C timeout 3 pactl get-sink-volume @DEFAULT_SINK@")
                    } else if (isSet && cmd.indexOf("mic-set-volume") !== -1) {
                        root.sourceVolumeSetPending = false
                        if (root.pendingSourceVolume >= 0)
                            sourceVolTimer.restart()
                        else
                            exec.run("timeout 3 noxis-cc-helpers mic-get-volume")
                    } else if (isSet && cmd.indexOf("set-sink-mute") !== -1) {
                        root.mutePending = false
                        exec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
                    } else if (isSet && cmd.indexOf("mic-set-mute") !== -1) {
                        root.micMutePending = false
                        exec.run("timeout 3 noxis-cc-helpers mic-get-mute")
                    }
                    return
                }
                if (isSet && cmd.indexOf("set-sink-volume") !== -1)
                    root.sinkVolumeSetPending = false
                if (isSet && cmd.indexOf("mic-set-volume") !== -1)
                    root.sourceVolumeSetPending = false
                if (isSet && cmd.indexOf("set-sink-mute") !== -1)
                    root.mutePending = false
                if (isSet && cmd.indexOf("mic-set-mute") !== -1)
                    root.micMutePending = false
                if (isGet || isSet) {
                    root.audioError = i18n("Audio command failed (exited %1).", exitCode)
                    if (isSet)
                        Qt.callLater(root.refresh)
                }
                return
            }
            if (cmd.indexOf("pactl get-sink-volume") !== -1) {
                root.audioError = ""
                var m = stdout.match(/(\d+)%/)
                if (m && !volumeSlider.pressed && root.pendingSinkVolume < 0
                        && !root.sinkVolumeSetPending && !sinkVolTimer.running) {
                    const vol = Number(m[1])
                    root.syncing = true
                    volumeSlider.value = Math.min(vol, root.volumeMax)
                    root.syncing = false
                }
            } else if (cmd.indexOf("pactl get-sink-mute") !== -1) {
                if (root.mutePending)
                    return
                root.audioError = ""
                root.syncing = true
                muteBox.checked = stdout.toLowerCase().indexOf("yes") !== -1
                root.syncing = false
            } else if (cmd.indexOf("mic-get-volume") !== -1 || cmd.indexOf("pactl get-source-volume") !== -1) {
                root.audioError = ""
                var m2 = stdout.match(/(\d+)%/)
                if (m2 && !micSlider.pressed && root.pendingSourceVolume < 0
                        && !root.sourceVolumeSetPending && !sourceVolTimer.running) {
                    const mvol = Number(m2[1])
                    root.syncing = true
                    micSlider.value = Math.min(mvol, root.volumeMax)
                    root.syncing = false
                }
            } else if (cmd.indexOf("mic-get-mute") !== -1 || cmd.indexOf("pactl get-source-mute") !== -1) {
                if (root.micMutePending)
                    return
                root.audioError = ""
                root.syncing = true
                micSwitch.checked = stdout.toLowerCase().indexOf("yes") === -1
                root.syncing = false
            } else if (cmd.indexOf("set-sink-volume") !== -1) {
                root.audioError = ""
                root.sinkVolumeSetPending = false
                if (root.pendingSinkVolume >= 0)
                    sinkVolTimer.restart()
            } else if (cmd.indexOf("mic-set-volume") !== -1) {
                root.audioError = ""
                root.sourceVolumeSetPending = false
                if (root.pendingSourceVolume >= 0)
                    sourceVolTimer.restart()
            } else if (cmd.indexOf("set-sink-mute") !== -1) {
                root.audioError = ""
                root.mutePending = false
                exec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
            } else if (cmd.indexOf("mic-set-mute") !== -1) {
                root.audioError = ""
                root.micMutePending = false
                exec.run("timeout 3 noxis-cc-helpers mic-get-mute")
            } else if (cmd.indexOf("set-") !== -1) {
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
                const v = root.pendingSinkVolume
                root.pendingSinkVolume = -1
                root.sinkVolumeSetPending = true
                exec.run("LC_ALL=C timeout 3 pactl set-sink-volume @DEFAULT_SINK@ " + v + "%")
            }
        }
    }

    Timer {
        id: sourceVolTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingSourceVolume >= 0) {
                const vol = root.pendingSourceVolume
                root.pendingSourceVolume = -1
                root.sourceVolumeSetPending = true
                exec.run("timeout 3 noxis-cc-helpers mic-set-volume " + vol)
            }
        }
    }

    Timer {
        id: externalPoll
        interval: 2000
        repeat: true
        running: root.panelActive && root.visible
        onTriggered: {
            if (exec.idle && !volumeSlider.pressed && !micSlider.pressed
                    && root.pendingSinkVolume < 0 && root.pendingSourceVolume < 0
                    && !root.sinkVolumeSetPending && !root.sourceVolumeSetPending
                    && !root.mutePending && !root.micMutePending)
                root.refresh()
        }
    }

    function refresh() {
        exec.run("LC_ALL=C timeout 3 pactl get-sink-volume @DEFAULT_SINK@")
        exec.run("LC_ALL=C timeout 3 pactl get-sink-mute @DEFAULT_SINK@")
        exec.run("timeout 3 noxis-cc-helpers mic-get-volume")
        exec.run("timeout 3 noxis-cc-helpers mic-get-mute")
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
                    to: root.volumeMax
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
                enabled: !root.mutePending
                onToggled: {
                    if (root.syncing || root.mutePending)
                        return
                    root.mutePending = true
                    exec.run("LC_ALL=C timeout 3 pactl set-sink-mute @DEFAULT_SINK@ " + (checked ? "1" : "0"))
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
                    enabled: !root.micMutePending
                    onToggled: {
                        if (root.syncing || root.micMutePending)
                            return
                        root.micMutePending = true
                        exec.run("timeout 3 noxis-cc-helpers mic-set-mute " + (checked ? "0" : "1"))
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
                    to: root.volumeMax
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
