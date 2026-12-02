import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    property bool syncing: false
    property int pendingSinkVolume: -1
    property int pendingSourceVolume: -1
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (exitCode !== 0)
                return
            if (cmd.indexOf("pactl get-sink-volume") === 0) {
                var m = stdout.match(/(\d+)%/)
                if (m) {
                    const vol = Number(m[1])
                    root.syncing = true
                    volumeSlider.to = vol > 100 ? Math.min(150, Math.ceil(vol / 10) * 10) : 100
                    volumeSlider.value = Math.min(vol, volumeSlider.to)
                    root.syncing = false
                }
            } else if (cmd.indexOf("pactl get-sink-mute") === 0) {
                root.syncing = true
                muteBox.checked = stdout.indexOf("yes") !== -1
                root.syncing = false
            } else if (cmd.indexOf("pactl get-source-volume") === 0) {
                var m2 = stdout.match(/(\d+)%/)
                if (m2) {
                    const mvol = Number(m2[1])
                    root.syncing = true
                    micSlider.to = mvol > 100 ? Math.min(150, Math.ceil(mvol / 10) * 10) : 100
                    micSlider.value = Math.min(mvol, micSlider.to)
                    root.syncing = false
                }
            } else if (cmd.indexOf("pactl get-source-mute") === 0) {
                root.syncing = true
                micSwitch.checked = stdout.indexOf("yes") === -1
                root.syncing = false
            }
        }
    }

    Timer {
        id: sinkVolTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingSinkVolume >= 0) {
                exec.run("pactl set-sink-volume @DEFAULT_SINK@ " + root.pendingSinkVolume + "%")
                root.pendingSinkVolume = -1
            }
        }
    }

    Timer {
        id: sourceVolTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.pendingSourceVolume >= 0) {
                exec.run("pactl set-source-volume @DEFAULT_SOURCE@ " + root.pendingSourceVolume + "%")
                root.pendingSourceVolume = -1
            }
        }
    }

    function refresh() {
        exec.run("pactl get-sink-volume @DEFAULT_SINK@")
        exec.run("pactl get-sink-mute @DEFAULT_SINK@")
        exec.run("pactl get-source-volume @DEFAULT_SOURCE@")
        exec.run("pactl get-source-mute @DEFAULT_SOURCE@")
    }

    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh()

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
                        exec.run("pactl set-sink-mute @DEFAULT_SINK@ " + (checked ? "1" : "0"))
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

            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Switch {
                    id: micSwitch
                    checked: true
                    onToggled: {
                        if (!root.syncing)
                            exec.run("pactl set-source-mute @DEFAULT_SOURCE@ " + (checked ? "0" : "1"))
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
