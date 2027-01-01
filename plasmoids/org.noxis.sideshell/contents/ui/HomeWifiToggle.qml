import QtQuick
import QtQuick.Layouts
import org.kde.plasma.networkmanagement as PlasmaNM

// PlasmaNM Home Wi-Fi toggle. Isolated so a missing/broken plasma-nm QML stack
// cannot prevent Home from loading.
ToggleCard {
    id: wifiCard
    anchors.fill: parent
    text: i18n("Wi-Fi")
    iconName: "network-wireless"
    property color accentColor: "#2ecfff"
    accent: accentColor

    readonly property bool wifiAdministrativelyEnabled:
        !PlasmaNM.Configuration.airplaneModeEnabled
        && wifiDevices.wirelessDeviceAvailable
        && wifiEnabled.wirelessHwEnabled

    PlasmaNM.Handler {
        id: wifiHandler
    }
    PlasmaNM.EnabledConnections {
        id: wifiEnabled
        function rebindWifi() {
            wifiCard.checked = Qt.binding(() =>
                wifiCard.wifiAdministrativelyEnabled && wifiEnabled.wirelessEnabled
            )
        }
        onWirelessEnabledChanged: rebindWifi()
        onWirelessHwEnabledChanged: rebindWifi()
        Component.onCompleted: rebindWifi()
    }
    PlasmaNM.AvailableDevices {
        id: wifiDevices
        onWirelessDeviceAvailableChanged: wifiEnabled.rebindWifi()
    }
    Connections {
        target: PlasmaNM.Configuration
        function onAirplaneModeEnabledChanged() {
            wifiEnabled.rebindWifi()
        }
    }

    checked: wifiAdministrativelyEnabled && wifiEnabled.wirelessEnabled
    enabled: wifiAdministrativelyEnabled
    onToggled: function(checked) {
        wifiHandler.enableWireless(checked)
        Qt.callLater(wifiEnabled.rebindWifi)
    }
}
