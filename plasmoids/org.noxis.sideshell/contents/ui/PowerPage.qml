import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property string batteryText: i18n("Reading…")
    property string activeProfile: ""
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "noxis-cc-helpers power-status") {
                const out = (stdout || "").trim()
                root.batteryText = out.length ? out : i18n("No battery info")
            } else if (cmd === "powerprofilesctl get") {
                if (exitCode === 0)
                    root.activeProfile = (stdout || "").trim()
            } else if (cmd.indexOf("powerprofilesctl set ") === 0) {
                exec.run("powerprofilesctl get")
            }
        }
    }

    function refresh() {
        exec.run("noxis-cc-helpers power-status")
        exec.run("powerprofilesctl get")
    }

    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh()

    PlasmaComponents3.Label {
        text: i18n("Battery")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 6
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        PlasmaComponents3.Label {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            wrapMode: Text.WordWrap
            text: root.batteryText
            color: "white"
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Power profile")
        color: "white"
        font.bold: true
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        Repeater {
            model: [
                { label: i18n("Balanced"), profile: "balanced" },
                { label: i18n("Performance"), profile: "performance" },
                { label: i18n("Power saver"), profile: "power-saver" }
            ]
            delegate: Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.6
                radius: 8
                color: root.activeProfile === modelData.profile
                       ? Qt.rgba(0.18, 0.81, 1.0, 0.22)
                       : Qt.rgba(1, 1, 1, 0.07)
                border.color: root.activeProfile === modelData.profile
                              ? root.accent
                              : Qt.rgba(1, 1, 1, 0.08)
                border.width: root.activeProfile === modelData.profile ? 1.5 : 1

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    text: modelData.label
                    color: "white"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.activeProfile = modelData.profile
                        exec.run("powerprofilesctl set " + modelData.profile)
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Profiles via powerprofilesctl when available. Use Advanced for Powerdevil settings.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    Item { Layout.fillHeight: true }
}
