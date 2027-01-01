import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.bluezqt as BluezQt
import org.kde.plasma.private.bluetooth as PlasmaBt

// BlueDevil / BluezQt backend. Isolated so a missing BlueDevil/BluezQt QML stack
// cannot prevent the page shell from loading.
// Device list: paired devices, including blocked ones with Unblock.
ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing
    Layout.fillWidth: true
    Layout.fillHeight: true

    property bool panelActive: true
    property bool powerPending: false
    property bool powerWanted: false
    property string powerError: ""
    readonly property color accent: "#2ecfff"
    readonly property bool adapterPresent:
        BluezQt.Manager.adapters.length > 0
        || BluezQt.Manager.bluetoothBlocked
    readonly property bool bluetoothOn: BluezQt.Manager.bluetoothOperational
    readonly property bool hardBlocked:
        BluezQt.Manager.rfkill
        && BluezQt.Manager.rfkill.state === BluezQt.Rfkill.HardBlocked

    function setBluetoothEnabled(enable) {
        root.powerError = ""
        if (enable && root.hardBlocked) {
            root.powerError = i18n("Bluetooth is blocked by a hardware switch.")
            root.rebindSwitch()
            return
        }
        root.powerPending = true
        root.powerWanted = enable
        BluezQt.Manager.bluetoothBlocked = !enable
        BluezQt.Manager.adapters.forEach(adapter => {
            adapter.powered = enable
        })
        powerSettle.restart()
    }

    function finishPowerRequest() {
        if (!root.powerPending)
            return
        if (root.bluetoothOn === root.powerWanted) {
            root.powerPending = false
            root.powerError = ""
            powerSettle.stop()
            root.rebindSwitch()
            return
        }
        if (powerSettle.running)
            return
        root.powerPending = false
        if (root.hardBlocked)
            root.powerError = i18n("Bluetooth is blocked by a hardware switch.")
        else
            root.powerError = i18n("Could not change Bluetooth power.")
        root.rebindSwitch()
    }

    function rebindSwitch() {
        if (root.powerPending) {
            btSwitch.checked = root.powerWanted
            return
        }
        btSwitch.checked = Qt.binding(() => root.bluetoothOn)
    }

    function toggleDevice(deviceModel) {
        if (!deviceModel || !deviceModel.Device)
            return
        if (deviceModel.Connecting || deviceModel.Disconnecting)
            return
        if (deviceModel.Blocked) {
            deviceModel.Device.blocked = false
            return
        }
        if (deviceModel.Connected) {
            const call = deviceModel.Device.disconnectFromDevice()
            PlasmaBt.SharedDevicesStateProxyModel.registerDisconnectingCallForDeviceUbi(call, deviceModel.Ubi)
        } else {
            const call = deviceModel.Device.connectToDevice()
            PlasmaBt.SharedDevicesStateProxyModel.registerConnectingCallForDeviceUbi(call, deviceModel.Ubi)
        }
    }

    PlasmaBt.DevicesProxyModel {
        id: devicesModel
        hideBlockedDevices: false
        sourceModel: PlasmaBt.SharedDevicesStateProxyModel
    }

    KItemModels.KSortFilterProxyModel {
        id: pairedDevices
        sourceModel: devicesModel
        filterRowCallback: function(source_row, source_parent) {
            const idx = devicesModel.index(source_row, 0, source_parent)
            let role = 365
            try {
                if (devicesModel.KItemModels && devicesModel.KItemModels.KRoleNames)
                    role = devicesModel.KItemModels.KRoleNames.role("Paired")
            } catch (e) {}
            return devicesModel.data(idx, role) === true
        }
    }

    Timer {
        id: powerSettle
        interval: 2500
        repeat: false
        onTriggered: root.finishPowerRequest()
    }

    Component.onCompleted: rebindSwitch()
    Connections {
        target: BluezQt.Manager
        function onBluetoothOperationalChanged() { root.finishPowerRequest(); root.rebindSwitch() }
        function onBluetoothBlockedChanged() { root.finishPowerRequest(); root.rebindSwitch() }
        function onAdaptersChanged() { root.rebindSwitch() }
    }

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents3.Switch {
            id: btSwitch
            checked: false
            enabled: root.adapterPresent && !root.hardBlocked
            onToggled: {
                root.setBluetoothEnabled(checked)
            }
        }
        PlasmaComponents3.Label {
            text: i18n("Bluetooth adapter")
            color: "white"
            Layout.fillWidth: true
        }
    }

    PlasmaComponents3.Label {
        visible: root.powerError.length > 0 || root.hardBlocked
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.powerError.length
              ? root.powerError
              : i18n("Bluetooth is blocked by a hardware switch.")
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        text: i18n("Paired devices")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        Layout.preferredHeight: Kirigami.Units.gridUnit * 14
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        ListView {
            id: deviceView
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            clip: true
            model: root.panelActive && root.bluetoothOn ? pairedDevices : null
            spacing: Kirigami.Units.smallSpacing
            boundsBehavior: Flickable.StopAtBounds

            delegate: RowLayout {
                width: deviceView.width
                spacing: Kirigami.Units.smallSpacing

                required property var model

                Kirigami.Icon {
                    source: model.Connected ? "network-bluetooth-activated" : "network-bluetooth"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Layout.preferredWidth
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: model.DeviceFullName || model.Name || model.Address
                        color: "white"
                        elide: Text.ElideRight
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: {
                            if (model.Blocked)
                                return i18n("Blocked · %1", model.Address)
                            if (model.Connecting)
                                return i18n("Connecting…")
                            if (model.Disconnecting)
                                return i18n("Disconnecting…")
                            if (model.ConnectionFailed)
                                return i18n("Connection failed · %1", model.Address)
                            if (model.Connected)
                                return i18n("Connected · %1", model.Address)
                            return model.Address || ""
                        }
                        color: Qt.rgba(1, 1, 1, 0.45)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.family: "monospace"
                    }
                }
                PlasmaComponents3.BusyIndicator {
                    visible: model.Connecting || model.Disconnecting
                    running: visible
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                PlasmaComponents3.Button {
                    text: model.Blocked
                          ? i18n("Unblock")
                          : (model.Connected ? i18n("Disconnect") : i18n("Connect"))
                    enabled: root.adapterPresent && root.bluetoothOn
                             && !model.Connecting && !model.Disconnecting
                    onClicked: root.toggleDevice(model)
                }
            }

            Loader {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                active: deviceView.count === 0
                visible: status === Loader.Ready
                sourceComponent: PlasmaExtras.PlaceholderMessage {
                    iconName: root.adapterPresent ? "network-bluetooth" : "network-bluetooth-inactive"
                    text: {
                        if (!root.adapterPresent)
                            return i18n("No Bluetooth adapter or service unavailable.")
                        if (!root.bluetoothOn)
                            return i18n("Bluetooth is disabled")
                        return i18n("No paired devices.")
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Uses Plasma’s Bluetooth applet backend. Pair new devices in Advanced settings.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
