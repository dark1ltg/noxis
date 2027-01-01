import QtQuick
import QtQuick.Layouts
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.batterymonitor
import org.kde.plasma.private.battery

// PowerDevil battery model and power-profile control. Isolated so a missing
// battery/powerdevil QML module cannot prevent the Power page shell from loading.
// Summary uses a present system battery; peripheral, empty-bay, desktop, and UPS
// states stay off the laptop charge readout.
ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing
    Layout.fillWidth: true

    readonly property color accent: "#2ecfff"
    readonly property var profileMeta: ({
        "balanced": i18n("Balanced"),
        "performance": i18n("Performance"),
        "power-saver": i18n("Power saver")
    })
    readonly property bool laptopBatteryPresent: battery.hasCumulative
    readonly property bool emptyBatteryBay: battery.hasInternalBatteries && !battery.hasCumulative
    readonly property bool desktopLike: !battery.hasInternalBatteries
    readonly property bool acConnected: battery.hasBatteries ? battery.pluggedIn : true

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

    function isSystemBatteryType(typeName) {
        return typeName === "Battery" || typeName === "Ups"
    }

    function remainingText() {
        if (battery.smoothedRemainingMsec <= 0)
            return ""
        const formatted = KCoreAddons.Format.formatDuration(
            battery.smoothedRemainingMsec, KCoreAddons.FormatTypes.HideSeconds)
        if (battery.state === BatteryControlModel.Charging)
            return i18n("%1 until fully charged", formatted)
        if (battery.state === BatteryControlModel.Discharging)
            return i18n("%1 remaining", formatted)
        return ""
    }

    function batterySummary() {
        const lines = []
        if (root.emptyBatteryBay) {
            lines.push(i18n("Battery is not present in the bay"))
        } else if (root.laptopBatteryPresent) {
            if (battery.percent >= 0)
                lines.push(i18n("Battery at %1%", battery.percent))
            else
                lines.push(i18n("Battery level unknown"))
            lines.push(root.chargeStateText(battery.state))
            const remaining = root.remainingText()
            if (remaining.length)
                lines.push(remaining)
        } else if (root.desktopLike) {
            lines.push(i18n("Desktop / no battery detected"))
        }
        lines.push(root.acConnected ? i18n("AC: Connected") : i18n("AC: Disconnected"))
        return lines.join("\n")
    }

    function profileErrorText() {
        const err = profiles.profileError || ""
        if (!err.length)
            return ""
        const label = root.profileMeta[err] || err
        return i18n("Failed to activate %1 mode", label)
    }

    function holdText() {
        const holds = profiles.profileHolds || []
        if (!holds.length)
            return ""
        const lines = [i18np("An application is holding the current power profile.",
                             "%1 applications are holding the current power profile.",
                             holds.length)]
        for (let i = 0; i < holds.length; ++i) {
            const hold = holds[i]
            const name = hold.Name || i18n("Application")
            const reason = hold.Reason || ""
            lines.push(reason.length ? i18n("%1: %2", name, reason) : name)
        }
        return lines.join("\n")
    }

    function inhibitionText() {
        switch (profiles.inhibitionReason) {
        case "lap-detected":
            return i18n("Performance mode has been disabled to reduce heat generation because the computer has detected that it may be sitting on your lap.")
        case "high-operating-temperature":
            return i18n("Performance mode is unavailable because the computer is running too hot.")
        case "":
        case undefined:
            return ""
        default:
            return i18n("Performance mode is unavailable.")
        }
    }

    function degradationText() {
        if (profiles.activeProfile !== "performance")
            return ""
        switch (profiles.degradationReason) {
        case "lap-detected":
            return i18n("Performance may be lowered to reduce heat generation because the computer has detected that it may be sitting on your lap.")
        case "high-operating-temperature":
            return i18n("Performance may be reduced because the computer is running too hot.")
        case "":
        case undefined:
            return ""
        default:
            return i18n("Performance may be reduced.")
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Battery")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(Kirigami.Units.gridUnit * 6, batteryColumn.implicitHeight + Kirigami.Units.largeSpacing * 2)
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true
        ColumnLayout {
            id: batteryColumn
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing
            PlasmaComponents3.Label {
                id: batteryLabel
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: root.batterySummary()
                color: "white"
            }
            Repeater {
                model: battery
                delegate: PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: root.isSystemBatteryType(model.Type)
                    wrapMode: Text.WordWrap
                    text: {
                        const name = model.PrettyName || model.Type || i18n("Battery")
                        return i18n("%1: %2 %3%", name, root.chargeStateText(model.ChargeState), model.Percent)
                    }
                    color: Qt.rgba(1, 1, 1, 0.75)
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
            }
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Power profile")
        color: "white"
        font.bold: true
    }

    PlasmaComponents3.Label {
        visible: profiles.isTlpInstalled && (!profiles.isPowerProfileDaemonInstalled || profiles.profiles.length === 0)
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("The TLP service automatically controls power profiles.")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        visible: !profiles.isTlpInstalled
                 && (!profiles.isPowerProfileDaemonInstalled || profiles.profiles.length === 0)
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
                readonly property bool inhibited: profileId === "performance"
                                                 && (profiles.inhibitionReason || "").length > 0
                color: profiles.activeProfile === profileId
                       ? Qt.rgba(0.18, 0.81, 1.0, 0.22)
                       : Qt.rgba(1, 1, 1, 0.07)
                border.color: profiles.activeProfile === profileId
                              ? root.accent
                              : Qt.rgba(1, 1, 1, 0.08)
                border.width: profiles.activeProfile === profileId ? 1.5 : 1
                opacity: inhibited ? 0.45 : 1

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    text: root.profileMeta[profileId] || profileId
                    color: "white"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !inhibited
                    cursorShape: inhibited ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: {
                        if (profileId !== profiles.activeProfile)
                            profiles.setProfile(profileId)
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: root.holdText().length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.holdText()
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        visible: root.inhibitionText().length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.inhibitionText()
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        visible: root.degradationText().length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.degradationText()
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        visible: root.profileErrorText().length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.profileErrorText()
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
