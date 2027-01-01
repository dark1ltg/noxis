import QtQuick
import org.kde.bluezqt as BluezQt

// Isolated so a missing BlueDevil/BluezQt QML stack cannot prevent Home from loading.
ToggleCard {
    id: btCard
    anchors.fill: parent
    text: i18n("Bluetooth")
    iconName: "network-bluetooth"
    property color accentColor: "#2ecfff"
    accent: accentColor

    readonly property bool adapterPresent:
        BluezQt.Manager.adapters.length > 0
        || BluezQt.Manager.bluetoothBlocked

    function setBluetoothEnabled(enable) {
        BluezQt.Manager.bluetoothBlocked = !enable
        BluezQt.Manager.adapters.forEach(adapter => {
            adapter.powered = enable
        })
    }

    function rebindBluetooth() {
        btCard.checked = Qt.binding(() => BluezQt.Manager.bluetoothOperational)
        btCard.enabled = Qt.binding(() => btCard.adapterPresent)
    }

    Component.onCompleted: rebindBluetooth()

    Connections {
        target: BluezQt.Manager
        function onBluetoothOperationalChanged() { btCard.rebindBluetooth() }
        function onBluetoothBlockedChanged() { btCard.rebindBluetooth() }
        function onAdaptersChanged() { btCard.rebindBluetooth() }
    }

    checked: BluezQt.Manager.bluetoothOperational
    enabled: adapterPresent
    onToggled: function(checked) {
        btCard.setBluetoothEnabled(checked)
        Qt.callLater(btCard.rebindBluetooth)
    }
}
