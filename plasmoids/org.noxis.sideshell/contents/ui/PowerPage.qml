import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property string batteryText: i18n("Reading…")

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd.indexOf("upower") === 0 || cmd.indexOf("cat /sys/class/power_supply") === 0) {
                root.batteryText = stdout.trim().length ? stdout.trim() : i18n("No battery info")
            }
        }
    }

    Component.onCompleted: {
        exec.run("sh -c 'for b in /sys/class/power_supply/BAT*; do echo \"$b: $(cat $b/status 2>/dev/null) $(cat $b/capacity 2>/dev/null)%\"; done; echo AC: $(cat /sys/class/power_supply/A*/online 2>/dev/null | head -1)'")
    }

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
        PlasmaComponents3.Button {
            text: i18n("Balanced")
            onClicked: exec.run("powerprofilesctl set balanced")
        }
        PlasmaComponents3.Button {
            text: i18n("Performance")
            onClicked: exec.run("powerprofilesctl set performance")
        }
        PlasmaComponents3.Button {
            text: i18n("Power saver")
            onClicked: exec.run("powerprofilesctl set power-saver")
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
