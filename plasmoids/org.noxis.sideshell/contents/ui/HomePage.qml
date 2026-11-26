import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property string dndCookie: ""
    property bool dndPending: false
    readonly property color accent: "#2ecfff"

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd.indexOf("org.freedesktop.Notifications.Inhibit") !== -1) {
                root.dndCookie = (stdout || "").trim()
                root.dndPending = false
            } else if (cmd.indexOf("UnInhibit") !== -1) {
                root.dndCookie = ""
                root.dndPending = false
            }
        }
    }

    // Date / clock card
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
                text: i18n("Raven")
                color: Qt.rgba(1, 1, 1, 0.45)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Label {
                text: Qt.formatDate(new Date(), "MMMM yyyy")
                color: "white"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                font.weight: Font.DemiBold
            }
            PlasmaComponents3.Label {
                text: Qt.formatDate(new Date(), Locale.LongFormat)
                color: Qt.rgba(1, 1, 1, 0.75)
            }
            Item { Layout.fillHeight: true }
            PlasmaComponents3.Label {
                text: Qt.formatTime(new Date(), "hh:mm:ss")
                color: root.accent
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                font.weight: Font.Medium

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: parent.text = Qt.formatTime(new Date(), "hh:mm:ss")
                }
            }
        }
    }

    AccordionSection {
        title: i18n("Notifications")
        expanded: true

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 4
            radius: 8
            color: Qt.rgba(0, 0, 0, 0.25)
            PlasmaComponents3.Label {
                anchors.centerIn: parent
                text: i18n("No notifications")
                color: Qt.rgba(1, 1, 1, 0.45)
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

            component ToggleCard: Rectangle {
                id: card
                property alias text: label.text
                property string iconName: ""
                property bool checked: false
                signal toggled(bool checked)

                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
                radius: 10
                color: checked ? Qt.rgba(0.18, 0.81, 1.0, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                border.color: checked ? root.accent : Qt.rgba(1, 1, 1, 0.08)
                border.width: checked ? 1.5 : 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: card.iconName
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 1.4
                        Layout.preferredHeight: Layout.preferredWidth
                        color: card.checked ? root.accent : "white"
                    }
                    PlasmaComponents3.Label {
                        id: label
                        Layout.fillWidth: true
                        color: "white"
                        wrapMode: Text.WordWrap
                        font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        card.checked = !card.checked
                        card.toggled(card.checked)
                    }
                }
            }

            ToggleCard {
                id: dndCard
                text: i18n("Do Not Disturb")
                iconName: "notifications-disabled"
                onToggled: function(checked) {
                    if (root.dndPending)
                        return
                    root.dndPending = true
                    if (checked) {
                        exec.run("qdbus org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications.Inhibit noxis 'Do Not Disturb' {}")
                    } else if (root.dndCookie !== "") {
                        exec.run("qdbus org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications.UnInhibit " + root.dndCookie)
                    } else {
                        root.dndPending = false
                    }
                }
            }
            ToggleCard {
                text: i18n("Night Light")
                iconName: "redshift-status-on"
                onToggled: function(checked) {
                    const b = checked ? "true" : "false"
                    exec.run(
                        "sh -c " +
                        "\"dbus-send --session --type=method_call " +
                        "--dest=org.kde.KWin.NightLight /org/kde/KWin/NightLight " +
                        "org.freedesktop.DBus.Properties.Set " +
                        "string:org.kde.KWin.NightLight string:enabled variant:boolean:" + b +
                        " 2>/dev/null " +
                        "|| (kwriteconfig6 --file kwinrc --group NightColor --key Active " + b +
                        "; qdbus org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null " +
                        "|| qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true)\""
                    )
                }
            }
            ToggleCard {
                text: i18n("Wi‑Fi")
                iconName: "network-wireless"
                checked: true
                onToggled: function(checked) {
                    exec.run("nmcli radio wifi " + (checked ? "on" : "off"))
                }
            }
            ToggleCard {
                text: i18n("Bluetooth")
                iconName: "network-bluetooth"
                checked: true
                onToggled: function(checked) {
                    exec.run("bluetoothctl power " + (checked ? "on" : "off"))
                }
            }
        }
    }
}
