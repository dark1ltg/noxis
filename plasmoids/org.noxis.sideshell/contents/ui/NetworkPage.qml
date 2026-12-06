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
    // Tell SideShellBody to disable the outer Flickable; this page scrolls its own list.
    readonly property bool fillsViewport: true
    // Prefer a stable network key over ListView row indexes — scans reorder the model.
    property string passwordKey: ""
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

        onConnectionActivationFailed: function (connectionPath, message) {
            activationError.text = message && message.length
                ? message
                : i18n("Failed to connect to the network.")
            activationError.visible = true
        }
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

    // Local dialog: PlasmaNM.ForgetConnectionDialog is not in every plasma-nm
    // package (newer upstream only), and its absence makes the whole Side Shell fail to load.
    Kirigami.PromptDialog {
        id: forgetDialog
        property string connectionName: ""
        property string connectionPath: ""

        title: i18nc("@title:window", "Forget Connection")
        // Escape for PromptDialog rich text — SSIDs can contain &, <, >.
        subtitle: i18nc("@info", "Forget the connection “%1”?",
            connectionName.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"))
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel

        onAccepted: {
            // passwordKey is usually SpecificPath; connectionPath is the settings
            // path. Clear any open prompt/delay flags before removing either way.
            root.clearPasswordPrompt()
            handler.removeConnection(connectionPath)
        }
    }

    Connections {
        target: PlasmaNM.Configuration
        function onAirplaneModeEnabledChanged() {
            airplaneSwitch.checked = Qt.binding(() => PlasmaNM.Configuration.airplaneModeEnabled)
        }
    }

    Timer {
        id: scanTimer
        interval: 10200
        repeat: true
        running: root.panelActive
                 && root.visible
                 && availableDevices.wirelessDeviceAvailable
                 && !PlasmaNM.Configuration.airplaneModeEnabled
                 && enabledConnections.wirelessEnabled
                 && !connectionModel.delayModelUpdates
        onTriggered: handler.requestScan()
    }

    Component.onCompleted: if (root.panelActive) root.requestScanIfAllowed()
    Component.onDestruction: {
        if (forgetDialog.visible)
            forgetDialog.close()
        root.clearPasswordPrompt()
    }
    onPanelActiveChanged: {
        if (root.panelActive) {
            root.requestScanIfAllowed()
        } else {
            if (forgetDialog.visible)
                forgetDialog.close()
            root.clearPasswordPrompt()
        }
    }
    onVisibleChanged: {
        if (visible && root.panelActive) {
            root.requestScanIfAllowed()
        } else if (!visible) {
            if (forgetDialog.visible)
                forgetDialog.close()
            root.clearPasswordPrompt()
        }
    }

    function requestScanIfAllowed() {
        if (!availableDevices.wirelessDeviceAvailable)
            return
        if (PlasmaNM.Configuration.airplaneModeEnabled)
            return
        if (!enabledConnections.wirelessEnabled)
            return
        if (connectionModel.delayModelUpdates)
            return
        handler.requestScan()
    }

    function networkKey(model) {
        // Prefer D-Bus paths only. SSID/name is not unique when two APs share a name.
        return model.SpecificPath || model.ConnectionPath || ""
    }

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

    function findRowByKeyInModel(modelObj, key) {
        if (!key || !modelObj)
            return -1
        const count = modelObj.rowCount()
        for (let i = 0; i < count; ++i) {
            const idx = modelObj.index(i, 0)
            const specific = String(modelObj.data(idx, PlasmaNM.NetworkModel.SpecificPathRole) || "")
            const path = String(modelObj.data(idx, PlasmaNM.NetworkModel.ConnectionPathRole) || "")
            if (specific === key || path === key)
                return i
        }
        return -1
    }

    function findProxyRowByKey(key) {
        return root.findRowByKeyInModel(appletProxyModel, key)
    }

    function setDelayUpdatesAtProxyRow(row, delay) {
        if (row === undefined || row === null || row < 0)
            return false
        if (row >= appletProxyModel.rowCount())
            return false
        appletProxyModel.setData(
            appletProxyModel.index(row, 0),
            delay,
            PlasmaNM.NetworkModel.DelayModelUpdatesRole
        )
        return true
    }

    // Must be able to clear delay even when search filters the row out of the proxy,
    // otherwise connectionModel.delayModelUpdates sticks true and scanning freezes.
    function setDelayUpdatesForKey(key, delay) {
        if (!key)
            return
        if (root.setDelayUpdatesAtProxyRow(root.findProxyRowByKey(key), delay))
            return
        const sourceRow = root.findRowByKeyInModel(connectionModel, key)
        if (sourceRow < 0)
            return
        connectionModel.setData(
            connectionModel.index(sourceRow, 0),
            delay,
            PlasmaNM.NetworkModel.DelayModelUpdatesRole
        )
    }

    // Safety net: while any item has DelayModelUpdates set, PlasmaNM queues the
    // entire model. Never leave a flag behind if key lookup misses.
    function clearAllDelayFlags() {
        const count = connectionModel.rowCount()
        for (let i = 0; i < count; ++i) {
            const idx = connectionModel.index(i, 0)
            if (connectionModel.data(idx, PlasmaNM.NetworkModel.DelayModelUpdatesRole)) {
                connectionModel.setData(
                    idx,
                    false,
                    PlasmaNM.NetworkModel.DelayModelUpdatesRole
                )
            }
        }
    }

    function clearPasswordPrompt() {
        if (root.passwordKey)
            root.setDelayUpdatesForKey(root.passwordKey, false)
        root.clearAllDelayFlags()
        root.passwordKey = ""
        root.passwordDraft = ""
        // Drop stale error text when leaving a prompt so a prior failure does not
        // look like it belongs to the next join attempt.
        if (!activationError.visible)
            activationError.text = ""
    }

    // If the prompted network disappears from the visible list (search filter,
    // disconnect, etc.), drop the prompt so Cancel is not stranded off-screen
    // and delayModelUpdates cannot leak.
    function ensurePasswordPromptVisible() {
        if (!root.passwordKey)
            return
        if (root.findProxyRowByKey(root.passwordKey) < 0)
            root.clearPasswordPrompt()
    }

    function connectOrPrompt(model, proxyRow) {
        activationError.visible = false
        if (model.ConnectionState !== PlasmaNM.Enums.Deactivated) {
            handler.deactivateConnection(model.ConnectionPath, model.DevicePath)
            root.clearPasswordPrompt()
            return
        }
        if (root.needsPassword(model)) {
            const key = root.networkKey(model)
            if (!key)
                return
            // Already prompting for this network — keep what the user typed.
            if (root.passwordKey === key)
                return
            if (root.passwordKey)
                root.setDelayUpdatesForKey(root.passwordKey, false)
            root.passwordKey = key
            root.passwordDraft = ""
            if (proxyRow !== undefined && proxyRow !== null && proxyRow >= 0)
                root.setDelayUpdatesAtProxyRow(proxyRow, true)
            else
                root.setDelayUpdatesForKey(key, true)
            return
        }
        root.clearPasswordPrompt()
        if (!model.Uuid)
            handler.addAndActivateConnection(model.DevicePath, model.SpecificPath)
        else
            handler.activateConnection(model.ConnectionPath, model.DevicePath, model.SpecificPath)
    }

    function submitPassword(model, password) {
        // Do not trim: WPA passphrases may include leading/trailing spaces.
        const value = (password !== undefined && password !== null) ? String(password) : (root.passwordDraft || "")
        if (!value.length)
            return
        activationError.visible = false
        handler.addAndActivateConnection(model.DevicePath, model.SpecificPath, value)
        root.clearPasswordPrompt()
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

    Kirigami.InlineMessage {
        id: activationError
        Layout.fillWidth: true
        type: Kirigami.MessageType.Error
        visible: false
        showCloseButton: true
        text: ""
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
            // Match the scan timer: never scan while a password prompt holds delayModelUpdates.
            enabled: root.wifiAdministrativelyEnabled
                     && enabledConnections.wirelessEnabled
                     && !connectionModel.delayModelUpdates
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
        onTextChanged: {
            appletProxyModel.setFilterFixedString(text)
            root.ensurePasswordPromptVisible()
        }
    }

    Connections {
        target: appletProxyModel
        function onRowsRemoved() { root.ensurePasswordPromptVisible() }
        function onModelReset() { root.ensurePasswordPromptVisible() }
        function onLayoutChanged() { root.ensurePasswordPromptVisible() }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
        Layout.preferredHeight: Kirigami.Units.gridUnit * 18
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
                readonly property bool activating: model.ConnectionState === PlasmaNM.Enums.Activating
                readonly property bool deactivating: model.ConnectionState === PlasmaNM.Enums.Deactivating
                readonly property bool deactivated: model.ConnectionState === PlasmaNM.Enums.Deactivated
                readonly property string key: root.networkKey(model)
                readonly property bool showingPassword: root.passwordKey.length > 0 && root.passwordKey === row.key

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

                        // Tap the name to connect; keep action buttons outside so they
                        // receive clicks (a full-row MouseArea was eating them).
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: model.ItemUniqueName
                                color: "white"
                                elide: Text.ElideRight
                                font.weight: row.activated ? Font.DemiBold : Font.Normal

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton
                                                && model.Uuid
                                                && model.Type === PlasmaNM.Enums.Wireless) {
                                            forgetDialog.connectionName = model.ItemUniqueName
                                            forgetDialog.connectionPath = model.ConnectionPath
                                            forgetDialog.open()
                                            return
                                        }
                                        if (!row.deactivating)
                                            root.connectOrPrompt(model, row.index)
                                    }
                                }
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

                        PlasmaComponents3.BusyIndicator {
                            visible: row.activating || row.deactivating
                            running: visible
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        }

                        PlasmaComponents3.Button {
                            // Allow Connect when idle, Disconnect when active or Activating
                            // (cancel a stuck/pending association). Only Deactivating is blocked.
                            text: row.deactivated ? i18n("Connect") : i18n("Disconnect")
                            enabled: !row.deactivating
                            onClicked: root.connectOrPrompt(model, row.index)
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
                            onAccepted: if (acceptableInput) root.submitPassword(model, text)
                            // Restore draft on recycle/show; connectOrPrompt clears it for a new network.
                            onVisibleChanged: {
                                if (visible) {
                                    text = root.passwordDraft
                                    forceActiveFocus()
                                }
                            }
                        }

                        PlasmaComponents3.Button {
                            text: i18n("Join")
                            enabled: passwordField.acceptableInput
                            onClicked: root.submitPassword(model, passwordField.text)
                        }

                        PlasmaComponents3.Button {
                            text: i18n("Cancel")
                            onClicked: root.clearPasswordPrompt()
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
                        if (handler.scanning)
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
