import QtQuick
import org.kde.bluezqt as BluezQt

// BlueDevil / BluezQt Home toggle. Isolated so a missing BlueDevil/BluezQt QML
// stack cannot prevent Home from loading. Hard-blocked rfkill is reported on the card.
ToggleCard {
    id: btCard
    anchors.fill: parent
    text: i18n("Bluetooth")
    iconName: "network-bluetooth"
    property color accentColor: "#2ecfff"
    accent: accentColor

    property bool powerPending: false
    property bool powerWanted: false

    readonly property bool adapterPresent:
        BluezQt.Manager.adapters.length > 0
        || BluezQt.Manager.bluetoothBlocked
    readonly property bool hardBlocked:
        BluezQt.Manager.rfkill
        && BluezQt.Manager.rfkill.state === BluezQt.Rfkill.HardBlocked

    function setBluetoothEnabled(enable) {
        if (enable && btCard.hardBlocked) {
            Qt.callLater(btCard.rebindBluetooth)
            return
        }
        btCard.powerPending = true
        btCard.powerWanted = enable
        btCard.rebindBluetooth()
        BluezQt.Manager.bluetoothBlocked = !enable
        BluezQt.Manager.adapters.forEach(adapter => {
            adapter.powered = enable
        })
        powerSettle.restart()
    }

    function finishPowerRequest() {
        if (!btCard.powerPending)
            return
        if (BluezQt.Manager.bluetoothOperational === btCard.powerWanted) {
            btCard.powerPending = false
            powerSettle.stop()
            btCard.rebindBluetooth()
            return
        }
        if (powerSettle.running)
            return
        btCard.powerPending = false
        btCard.rebindBluetooth()
    }

    function rebindBluetooth() {
        if (btCard.powerPending)
            btCard.checked = btCard.powerWanted
        else
            btCard.checked = Qt.binding(() => BluezQt.Manager.bluetoothOperational)
        btCard.enabled = Qt.binding(() => btCard.adapterPresent && !btCard.hardBlocked)
    }

    Timer {
        id: powerSettle
        interval: 2500
        repeat: false
        onTriggered: btCard.finishPowerRequest()
    }

    Component.onCompleted: rebindBluetooth()

    Connections {
        target: BluezQt.Manager
        function onBluetoothOperationalChanged() { btCard.finishPowerRequest(); btCard.rebindBluetooth() }
        function onBluetoothBlockedChanged() { btCard.finishPowerRequest(); btCard.rebindBluetooth() }
        function onAdaptersChanged() { btCard.rebindBluetooth() }
    }

    checked: BluezQt.Manager.bluetoothOperational
    enabled: adapterPresent && !hardBlocked
    onToggled: function(checked) {
        btCard.setBluetoothEnabled(checked)
    }
}
