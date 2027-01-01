import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.batterymonitor
import org.kde.plasma.private.battery

// Isolated so a missing battery/powerdevil QML module cannot prevent the Power page shell from loading.
ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    readonly property color accent: "#2ecfff"
    readonly property var profileMeta: ({
        "balanced": i18n("Balanced"),
        "performance": i18n("Performance"),
        "power-saver": i18n("Power saver")
    })

    PowerProfilesControl {
        id: profiles
        isSilent: true
    }

    BatteryControlModel {
        id: battery
    }

    function chargeStateText(state) {
        switch (state) {
        case BatteryControlModel.Charging:
            return i18n("Charging")
        case BatteryControlModel.Discharging:
            return i18n("Discharging")
        case BatteryControlModel.FullyCharged:
            return i18n("Fully charged")
        case BatteryControlModel.NoCharge:
            return i18n("Not charging")
        default:
            return i18n("Unknown")
        }
    }

    function batterySummary() {
        const lines = []
        if (battery.hasBatteries) {
            if (battery.percent >= 0)
                lines.push(i18n("Battery at %1%", battery.percent))
            else
                lines.push(i18n("Battery level unknown"))
            lines.push(root.chargeStateText(battery.state))
            if (battery.smoothedRemainingMsec > 0) {
                const mins = Math.round(battery.smoothedRemainingMsec / 60000)
                if (battery.state === BatteryControlModel.Charging)
                    lines.push(i18n("%1 min until fully charged", mins))
                else if (battery.state === BatteryControlModel.Discharging)
                    lines.push(i18n("%1 min remaining", mins))
            }
        } else {
            lines.push(i18n("Desktop / no battery detected"))
        }
        lines.push(battery.pluggedIn ? i18n("AC: Connected") : i18n("AC: Disconnected"))
        return lines.join("\n")
    }

    PlasmaComponents3.Label {
        text: i18n("Battery")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(Kirigami.Units.gridUnit * 6, batteryLabel.implicitHeight + Kirigami.Units.largeSpacing * 2)
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true
        PlasmaComponents3.Label {
            id: batteryLabel
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            wrapMode: Text.WordWrap
            text: root.batterySummary()
            color: "white"
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Power profile")
        color: "white"
        font.bold: true
    }

    PlasmaComponents3.Label {
        visible: !profiles.isPowerProfileDaemonInstalled || profiles.profiles.length === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Power profiles unavailable on this system.")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: profiles.isPowerProfileDaemonInstalled && profiles.profiles.length > 0
        Repeater {
            model: profiles.profiles
            delegate: Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.6
                radius: 8
                readonly property string profileId: modelData
                color: profiles.activeProfile === profileId
                       ? Qt.rgba(0.18, 0.81, 1.0, 0.22)
                       : Qt.rgba(1, 1, 1, 0.07)
                border.color: profiles.activeProfile === profileId
                              ? root.accent
                              : Qt.rgba(1, 1, 1, 0.08)
                border.width: profiles.activeProfile === profileId ? 1.5 : 1

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    text: root.profileMeta[profileId] || profileId
                    color: "white"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (profileId !== profiles.activeProfile)
                            profiles.setProfile(profileId)
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: profiles.profileHolds.length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("An application is holding the current power profile.")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        visible: (profiles.profileError || "").length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: profiles.profileError
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Uses Plasma’s Power and Battery applet backend. Use Advanced for Powerdevil settings.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
