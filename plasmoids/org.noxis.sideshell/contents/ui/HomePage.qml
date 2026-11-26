import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    ExecHelper { id: exec }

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
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            text: i18n("Do Not Disturb")
            icon.name: "notifications-disabled"
            checkable: true
            onToggled: {
                // Plasma notification inhibit via dbus (best-effort)
                exec.run("qdbus org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications.Inhibit noxis 'Do Not Disturb' {}")
            }
        }
        PlasmaComponents3.Button {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            text: i18n("Night Light")
            icon.name: "redshift-status-on"
            checkable: true
            onToggled: {
                exec.run(checked
                    ? "qdbus org.kde.KWin /ColorCorrect org.kde.kwin.ColorCorrect.setEnabled true"
                    : "qdbus org.kde.KWin /ColorCorrect org.kde.kwin.ColorCorrect.setEnabled false")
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
