import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.bluezqt as BluezQt
import org.kde.plasma.private.bluetooth as PlasmaBt

// Isolated so a missing BlueDevil/BluezQt QML stack cannot prevent the page shell from loading.
ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing
    Layout.fillWidth: true
    Layout.fillHeight: true

    property bool panelActive: true
    readonly property color accent: "#2ecfff"
    readonly property bool adapterPresent:
        BluezQt.Manager.adapters.length > 0
        || BluezQt.Manager.bluetoothBlocked
    readonly property bool bluetoothOn: BluezQt.Manager.bluetoothOperational

    function setBluetoothEnabled(enable) {
        BluezQt.Manager.bluetoothBlocked = !enable
        BluezQt.Manager.adapters.forEach(adapter => {
            adapter.powered = enable
        })
    }

    function rebindSwitch() {
        btSwitch.checked = Qt.binding(() => root.bluetoothOn)
    }

    function toggleDevice(deviceModel) {
        if (!deviceModel || !deviceModel.Device)
            return
        if (deviceModel.Connecting || deviceModel.Disconnecting)
            return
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
        hideBlockedDevices: true
        sourceModel: PlasmaBt.SharedDevicesStateProxyModel
    }

    Component.onCompleted: rebindSwitch()
    Connections {
        target: BluezQt.Manager
        function onBluetoothOperationalChanged() { root.rebindSwitch() }
        function onBluetoothBlockedChanged() { root.rebindSwitch() }
    }

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents3.Switch {
            id: btSwitch
            checked: false
            enabled: root.adapterPresent
            onToggled: {
                root.setBluetoothEnabled(checked)
                Qt.callLater(root.rebindSwitch)
            }
        }
        PlasmaComponents3.Label {
            text: i18n("Bluetooth adapter")
            color: "white"
            Layout.fillWidth: true
        }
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
            model: root.panelActive && root.bluetoothOn ? devicesModel : null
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
                    text: model.Connected ? i18n("Disconnect") : i18n("Connect")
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
