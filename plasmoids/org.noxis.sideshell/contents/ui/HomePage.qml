import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property string dndCookie: ""
    property bool dndPending: false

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

    PlasmaComponents3.Label {
        text: i18n("Raven")
        font.bold: true
        color: "white"
        opacity: 0.7
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            PlasmaComponents3.Label {
                text: Qt.formatDate(new Date(), "MMMM yyyy")
                color: "white"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            }
            PlasmaComponents3.Label {
                text: Qt.formatDate(new Date(), Locale.LongFormat)
                color: "white"
                opacity: 0.85
            }
            PlasmaComponents3.Label {
                text: Qt.formatTime(new Date(), Locale.ShortFormat)
                color: "white"
                opacity: 0.6
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            Item { Layout.fillHeight: true }
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Notifications")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 5
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        PlasmaComponents3.Label {
            anchors.centerIn: parent
            text: i18n("No notifications")
            color: "white"
            opacity: 0.5
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Quick toggles")
        color: "white"
        font.bold: true
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            id: dndButton
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            text: i18n("Do Not Disturb")
            icon.name: "notifications-disabled"
            checkable: true
            onToggled: {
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
        PlasmaComponents3.Button {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            text: i18n("Night Light")
            icon.name: "redshift-status-on"
            checkable: true
            onToggled: {
                // Plasma 6 Night Light; dbus-send for typed boolean, then kwinrc fallback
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
        PlasmaComponents3.Button {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            text: i18n("Wi‑Fi")
            icon.name: "network-wireless"
            checkable: true
            checked: true
            onToggled: exec.run("nmcli radio wifi " + (checked ? "on" : "off"))
        }
        PlasmaComponents3.Button {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            text: i18n("Bluetooth")
            icon.name: "network-bluetooth"
            checkable: true
            checked: true
            onToggled: exec.run("bluetoothctl power " + (checked ? "on" : "off"))
        }
    }

    Item { Layout.fillHeight: true }
}
