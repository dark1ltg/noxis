import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.networkmanager as NMQt

/*
  Network page backed by the same PlasmaNM Handler / NetworkModel stack as
  the stock KDE networking applet. Wi-Fi scan, select, connect, password,
  disconnect, and forget live here. VPN creation and the full connection
  editor stay on Advanced → kcm_networkmanagement.
*/
ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    property bool panelActive: true
    property int passwordRow: -1
    property string passwordDraft: ""
    readonly property color accent: "#2ecfff"
    readonly property bool wifiAdministrativelyEnabled:
        !PlasmaNM.Configuration.airplaneModeEnabled
        && availableDevices.wirelessDeviceAvailable
        && enabledConnections.wirelessHwEnabled
    readonly property bool airplaneAvailable:
        availableDevices.modemDeviceAvailable || availableDevices.wirelessDeviceAvailable
    readonly property bool wwanAdministrativelyEnabled:
        !PlasmaNM.Configuration.airplaneModeEnabled
        && availableDevices.modemDeviceAvailable
        && enabledConnections.wwanHwEnabled

    PlasmaNM.Handler {
        id: handler
    }

    PlasmaNM.EnabledConnections {
        id: enabledConnections

        onWirelessEnabledChanged: wifiSwitch.checked = Qt.binding(() =>
            root.wifiAdministrativelyEnabled && enabledConnections.wirelessEnabled
        )
        onWwanEnabledChanged: wwanSwitch.checked = Qt.binding(() =>
            root.wwanAdministrativelyEnabled && enabledConnections.wwanEnabled
        )
    }

    PlasmaNM.AvailableDevices {
        id: availableDevices
    }

    PlasmaNM.NetworkStatus {
        id: networkStatus
    }

    PlasmaNM.NetworkModel {
        id: connectionModel
    }

    PlasmaNM.AppletProxyModel {
        id: appletProxyModel
        sourceModel: connectionModel
    }

    PlasmaNM.ForgetConnectionDialog {
        id: forgetDialog
        onAccepted: handler.removeConnection(connectionPath)
    }

    Timer {
        id: scanTimer
        interval: 10200
        repeat: true
        running: root.panelActive && root.visible && !PlasmaNM.Configuration.airplaneModeEnabled
        onTriggered: handler.requestScan()
    }

    Component.onCompleted: if (root.panelActive) handler.requestScan()
    onPanelActiveChanged: if (root.panelActive) handler.requestScan()
    onVisibleChanged: if (visible && root.panelActive) handler.requestScan()

    function subtitleFor(model) {
        if (model.ConnectionState === PlasmaNM.Enums.Activating
                || model.ConnectionState === PlasmaNM.Enums.Deactivating) {
            return model.Type === PlasmaNM.Enums.Vpn ? model.VpnState : model.DeviceState
        }
        if (model.Uuid && model.ConnectionState === PlasmaNM.Enums.Deactivated)
            return model.LastUsed
        if (model.Type === PlasmaNM.Enums.Wireless && model.Signal > 0)
            return i18nc("@info:status Wi-Fi signal strength percent", "%1%", model.Signal)
        return model.SecurityTypeString || ""
    }

    function needsPassword(model) {
        if (model.Uuid)
            return false
        if (model.Type !== PlasmaNM.Enums.Wireless)
            return false
        const sec = model.SecurityType
        return sec === PlasmaNM.Enums.StaticWep
            || sec === PlasmaNM.Enums.WpaPsk
            || sec === PlasmaNM.Enums.Wpa2Psk
            || sec === PlasmaNM.Enums.SAE
    }

    function setDelayUpdates(row, delay) {
        if (row < 0 || row >= appletProxyModel.rowCount())
            return
        appletProxyModel.setData(
            appletProxyModel.index(row, 0),
            delay,
            PlasmaNM.NetworkModel.DelayModelUpdatesRole
        )
    }

    function connectOrPrompt(row, model) {
        if (model.ConnectionState !== PlasmaNM.Enums.Deactivated) {
            handler.deactivateConnection(model.ConnectionPath, model.DevicePath)
            root.passwordRow = -1
            root.passwordDraft = ""
            root.setDelayUpdates(row, false)
            return
        }
        if (root.needsPassword(model)) {
            root.passwordRow = row
            root.passwordDraft = ""
            root.setDelayUpdates(row, true)
            return
        }
        if (!model.Uuid)
            handler.addAndActivateConnection(model.DevicePath, model.SpecificPath)
        else
            handler.activateConnection(model.ConnectionPath, model.DevicePath, model.SpecificPath)
    }

    function submitPassword(row, model) {
        const password = (root.passwordDraft || "").trim()
        if (!password)
            return
        handler.addAndActivateConnection(model.DevicePath, model.SpecificPath, password)
        root.passwordRow = -1
        root.passwordDraft = ""
        root.setDelayUpdates(row, false)
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Information
        visible: networkStatus.connectivity === NMQt.NetworkManager.Portal
        text: i18n("You need to log in to this network")
        actions: [
            Kirigami.Action {
                text: i18nc("@action:button", "Log in")
                onTriggered: Qt.openUrlExternally(networkStatus.networkCheckUrl)
            }
        ]
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing

        PlasmaComponents3.Switch {
            id: wifiSwitch
            visible: availableDevices.wirelessDeviceAvailable
            enabled: root.wifiAdministrativelyEnabled
            checked: root.wifiAdministrativelyEnabled && enabledConnections.wirelessEnabled
            text: i18n("Wi‑Fi")
            onToggled: handler.enableWireless(checked)
        }

        PlasmaComponents3.Switch {
            id: wwanSwitch
            visible: availableDevices.modemDeviceAvailable
            enabled: root.wwanAdministrativelyEnabled
            checked: root.wwanAdministrativelyEnabled && enabledConnections.wwanEnabled
            text: i18n("Mobile")
            onToggled: handler.enableWwan(checked)
        }

        PlasmaComponents3.Switch {
            id: airplaneSwitch
            visible: root.airplaneAvailable
            checked: PlasmaNM.Configuration.airplaneModeEnabled
            text: i18n("Airplane")
            onToggled: {
                handler.enableAirplaneMode(checked)
                PlasmaNM.Configuration.airplaneModeEnabled = checked
            }
        }

        Item { Layout.fillWidth: true }

        PlasmaComponents3.ToolButton {
            icon.name: handler.scanning ? "view-refresh" : "network-wireless-symbolic"
            text: i18n("Scan")
            display: PlasmaComponents3.AbstractButton.TextBesideIcon
            enabled: root.wifiAdministrativelyEnabled && enabledConnections.wirelessEnabled
            onClicked: handler.requestScan()
            PlasmaComponents3.ToolTip {
                text: handler.scanning ? i18n("Scanning…") : i18n("Scan for networks")
            }
        }
    }

    PlasmaExtras.SearchField {
        id: searchField
        Layout.fillWidth: true
        placeholderText: i18n("Search networks…")
        onTextChanged: appletProxyModel.setFilterFixedString(text)
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 22
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        ListView {
            id: connectionView
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            clip: true
            spacing: Kirigami.Units.smallSpacing
            model: root.panelActive ? appletProxyModel : null
            currentIndex: -1
            boundsBehavior: Flickable.StopAtBounds
            section.property: "Section"
            section.delegate: PlasmaComponents3.Label {
                required property string section
                width: connectionView.width
                height: implicitHeight + Kirigami.Units.smallSpacing
                text: section
                color: Qt.rgba(1, 1, 1, 0.55)
                font.bold: true
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                verticalAlignment: Text.AlignBottom
            }

            delegate: Item {
                id: row
                required property var model
                required property int index
                width: connectionView.width
                height: column.implicitHeight

                readonly property bool activated: model.ConnectionState === PlasmaNM.Enums.Activated
                readonly property bool busy:
                    model.ConnectionState === PlasmaNM.Enums.Activating
                    || model.ConnectionState === PlasmaNM.Enums.Deactivating
                readonly property bool showingPassword: root.passwordRow === index

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: row.activated
                           ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                           : (rowHover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                    border.width: row.activated ? 1 : 0
                    border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)
                }

                HoverHandler {
                    id: rowHover
                }

                ColumnLayout {
                    id: column
                    width: parent.width
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.smallSpacing
                        Layout.rightMargin: Kirigami.Units.smallSpacing
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        Layout.bottomMargin: row.showingPassword ? 0 : Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            source: model.ConnectionIcon || "network-wired"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            MouseArea {
                                Layout.fillWidth: true
                                Layout.preferredHeight: nameCol.implicitHeight
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton
                                            && model.Uuid
                                            && model.Type === PlasmaNM.Enums.Wireless) {
                                        forgetDialog.connectionName = model.ItemUniqueName
                                        forgetDialog.connectionPath = model.ConnectionPath
                                        forgetDialog.open()
                                        return
                                    }
                                    if (!row.busy)
                                        root.connectOrPrompt(index, model)
                                }

                                ColumnLayout {
                                    id: nameCol
                                    width: parent.width
                                    spacing: 0
                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        text: model.ItemUniqueName
                                        color: "white"
                                        elide: Text.ElideRight
                                        font.weight: row.activated ? Font.DemiBold : Font.Normal
                                    }
                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        text: root.subtitleFor(model)
                                        color: Qt.rgba(1, 1, 1, 0.55)
                                        elide: Text.ElideRight
                                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                                        visible: text.length > 0
                                    }
                                }
                            }
                        }

                        PlasmaComponents3.BusyIndicator {
                            visible: row.busy
                            running: visible
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        }

                        PlasmaComponents3.Button {
                            text: row.activated || model.ConnectionState === PlasmaNM.Enums.Activating
                                  ? i18n("Disconnect")
                                  : i18n("Connect")
                            enabled: !row.busy
                            onClicked: root.connectOrPrompt(index, model)
                        }

                        PlasmaComponents3.ToolButton {
                            visible: !!model.Uuid && model.Type === PlasmaNM.Enums.Wireless
                            icon.name: "edit-delete-remove"
                            text: i18n("Forget")
                            display: PlasmaComponents3.AbstractButton.IconOnly
                            PlasmaComponents3.ToolTip { text: i18n("Forget this network") }
                            onClicked: {
                                forgetDialog.connectionName = model.ItemUniqueName
                                forgetDialog.connectionPath = model.ConnectionPath
                                forgetDialog.open()
                            }
                        }
                    }

                    RowLayout {
                        visible: row.showingPassword
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.gridUnit
                        Layout.rightMargin: Kirigami.Units.smallSpacing
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaExtras.PasswordField {
                            id: passwordField
                            Layout.fillWidth: true
                            placeholderText: i18n("Password")
                            validator: RegularExpressionValidator {
                                regularExpression: (model.SecurityType === PlasmaNM.Enums.StaticWep)
                                    ? /^(?:.{5}|[0-9a-fA-F]{10}|.{13}|[0-9a-fA-F]{26})$/
                                    : /^(?:.{8,64})$/
                            }
                            onTextChanged: root.passwordDraft = text
                            onAccepted: if (acceptableInput) root.submitPassword(index, model)
                            onVisibleChanged: {
                                if (visible) {
                                    text = ""
                                    root.passwordDraft = ""
                                    forceActiveFocus()
                                }
                            }
                        }

                        PlasmaComponents3.Button {
                            text: i18n("Join")
                            enabled: passwordField.acceptableInput
                            onClicked: root.submitPassword(index, model)
                        }

                        PlasmaComponents3.Button {
                            text: i18n("Cancel")
                            onClicked: {
                                root.passwordRow = -1
                                root.passwordDraft = ""
                                root.setDelayUpdates(index, false)
                            }
                        }
                    }
                }
            }

            Loader {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                active: connectionView.count === 0
                visible: status === Loader.Ready
                sourceComponent: PlasmaExtras.PlaceholderMessage {
                    iconName: {
                        if (PlasmaNM.Configuration.airplaneModeEnabled)
                            return "network-flightmode-on"
                        if (availableDevices.wirelessDeviceAvailable && !enabledConnections.wirelessEnabled)
                            return "network-wireless-off"
                        if (handler.scanning)
                            return "view-refresh"
                        return "network-wired"
                    }
                    text: {
                        if (PlasmaNM.Configuration.airplaneModeEnabled)
                            return i18n("Airplane mode is enabled")
                        if (availableDevices.wirelessDeviceAvailable && !enabledConnections.wirelessEnabled)
                            return i18n("Wi‑Fi is off")
                        if (handler.scanning || searchField.text.length === 0)
                            return i18n("Looking for networks…")
                        if (searchField.text.length > 0)
                            return i18n("No matches")
                        return i18n("No available connections")
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Uses Plasma’s NetworkManager applet backend. VPN, hotspots, and the full connection editor are under Advanced settings.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
