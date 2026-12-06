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
    property var shell: null
    property var openAdvanced: function (kcmId) {
        if (root.shell && root.shell.openAdvanced)
            root.shell.openAdvanced(kcmId || "")
        else if (kcmId && kcmId.length)
            Qt.openUrlExternally("systemsettings://" + kcmId)
    }
    // Tell SideShellBody to disable the outer Flickable; this page scrolls its own list.
    readonly property bool fillsViewport: true
    // Prefer a stable network key over ListView row indexes — scans reorder the model.
    property string passwordKey: ""
    property string passwordDraft: ""
    property int passwordSecurityType: 0
    property string lastActivationPath: ""
    // Alternate NM path (SpecificPath vs ConnectionPath) for failure matching.
    property string lastActivationAlt: ""
    // Reactive join guard — JS enabled{} blocks do not rebind on model dataChanged.
    property bool joinInFlight: false
    property bool promptActivating: false
    // True once we observe Activating after submit (avoids clearing joinInFlight
    // on the still-Deactivated frame right after addAndActivateConnection).
    property bool joinSawActivating: false
    readonly property color accent: "#2ecfff"
    readonly property var passwordValidatorRegex: (passwordSecurityType === PlasmaNM.Enums.StaticWep)
        ? /^(?:.{5}|[0-9a-fA-F]{10}|.{13}|[0-9a-fA-F]{26})$/
        : /^(?:.{8,64})$/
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
            // Match against lastActivationPath and lastActivationAlt (ConnectionPath
            // vs SpecificPath). While prompting / joinInFlight, also accept empty
            // path, exact passwordKey, or any path (NM often reports the new
            // Settings connection path after an unsaved PSK submit).
            const path = String(connectionPath || "")
            const prompt = root.passwordKey
            const last = root.lastActivationPath
            const alt = root.lastActivationAlt
            const inFlight = root.joinInFlight
            if (!prompt.length && !last.length && !alt.length && !inFlight)
                return
            const matchesLast = path.length > 0 && (path === last || path === alt || path === prompt)
            const matchesEmptyWhilePrompt = path.length === 0 && (prompt.length > 0 || inFlight)
            const matchesWhileJoin = inFlight && (prompt.length > 0 || last.length > 0)
            if (!matchesLast && !matchesEmptyWhilePrompt && !matchesWhileJoin)
                return
            root.joinInFlight = false
            root.promptActivating = false
            root.joinSawActivating = false
            activationError.text = message && message.length
                ? message
                : i18n("Failed to connect to the network.")
            activationError.visible = true
            // Leave password prompt open for retry when we were prompting.
        }
    }

    PlasmaNM.EnabledConnections {
        id: enabledConnections

        function rebindWifi() {
            wifiSwitch.checked = Qt.binding(() =>
                root.wifiAdministrativelyEnabled && enabledConnections.wirelessEnabled
            )
        }
        function rebindWwan() {
            wwanSwitch.checked = Qt.binding(() =>
                root.wwanAdministrativelyEnabled && enabledConnections.wwanEnabled
            )
        }

        onWirelessEnabledChanged: rebindWifi()
        onWirelessHwEnabledChanged: rebindWifi()
        onWwanEnabledChanged: rebindWwan()
        onWwanHwEnabledChanged: rebindWwan()
    }

    PlasmaNM.AvailableDevices {
        id: availableDevices
        onWirelessDeviceAvailableChanged: enabledConnections.rebindWifi()
        onModemDeviceAvailableChanged: enabledConnections.rebindWwan()
    }

    function notifyForeignFocus() {
        if (root.shell && root.shell.requestForeignFocus)
            root.shell.requestForeignFocus()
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

    // Inline forget confirm — avoids Kirigami.PromptDialog (needs applicationWindow
    // overlay) which breaks inside PlasmaCore.Dialog and can dismiss the Dock.
    property string forgetName: ""
    property string forgetPath: ""
    readonly property bool forgetOpen: forgetPath.length > 0

    function openForget(name, path) {
        root.forgetName = name || ""
        root.forgetPath = path || ""
    }
    function cancelForget() {
        root.forgetName = ""
        root.forgetPath = ""
    }
    function confirmForget() {
        const path = root.forgetPath
        // Only clear an open password prompt if it belongs to this connection.
        const clearingPrompt = root.passwordKey.length > 0 && root.passwordKey === path
        root.cancelForget()
        if (clearingPrompt)
            root.clearPasswordPrompt()
        if (path)
            handler.removeConnection(path)
    }

    Connections {
        target: PlasmaNM.Configuration
        function onAirplaneModeEnabledChanged() {
            airplaneSwitch.checked = Qt.binding(() => PlasmaNM.Configuration.airplaneModeEnabled)
            enabledConnections.rebindWifi()
            enabledConnections.rebindWwan()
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
                 && !root.joinInFlight
                 && !root.passwordKey
        onTriggered: handler.requestScan()
    }

    Component.onCompleted: if (root.panelActive) root.requestScanIfAllowed()
    Component.onDestruction: {
        root.cancelForget()
        root.clearPasswordPrompt()
    }
    onPanelActiveChanged: {
        if (root.panelActive) {
            root.requestScanIfAllowed()
        } else {
            root.cancelForget()
            root.clearPasswordPrompt()
        }
    }
    onVisibleChanged: {
        if (visible && root.panelActive) {
            root.requestScanIfAllowed()
        } else if (!visible) {
            root.cancelForget()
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
        // Scanning mid-join can drop the AP row and wipe the password prompt.
        if (root.joinInFlight || root.passwordKey.length > 0)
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
        if (model.ConnectionState === PlasmaNM.Enums.Activated) {
            if (model.Type === PlasmaNM.Enums.Wireless && model.Signal > 0)
                return i18nc("@info:status Connected with signal percent", "Connected · %1%", model.Signal)
            return i18nc("@info:status", "Connected")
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
        return !!appletProxyModel.setData(
            appletProxyModel.index(row, 0),
            delay,
            PlasmaNM.NetworkModel.DelayModelUpdatesRole
        )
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
        root.passwordSecurityType = 0
        root.lastActivationPath = ""
        root.lastActivationAlt = ""
        root.joinInFlight = false
        root.promptActivating = false
        root.joinSawActivating = false
        activationError.visible = false
        activationError.text = ""
    }

    // If the prompted network disappears from the visible list (search filter,
    // disconnect, etc.), drop the prompt so Cancel is not stranded off-screen
    // and delayModelUpdates cannot leak.
    function ensurePasswordPromptVisible() {
        if (!root.passwordKey)
            return
        // Keep the prompt through an in-flight join — scans can temporarily
        // drop the AP row keyed by SpecificPath and must not wipe fail state.
        if (root.joinInFlight || root.promptActivating)
            return
        // Do not clear just because search hid the row — only if the network
        // disappeared from the underlying model entirely. Top-level prompt bar
        // stays usable while search filters the list.
        if (root.findRowByKeyInModel(connectionModel, root.passwordKey) < 0)
            root.clearPasswordPrompt()
    }

    function isEnterpriseSecurity(model) {
        const sec = model.SecurityType
        return sec === PlasmaNM.Enums.WpaEap || sec === PlasmaNM.Enums.Wpa2Eap
            || sec === PlasmaNM.Enums.Wpa3SuiteB192 || sec === PlasmaNM.Enums.Leap
            || sec === PlasmaNM.Enums.DynamicWep
    }

    function connectOrPrompt(model, proxyRow) {
        activationError.visible = false
        // UnknownState is idle-ish — treat like Connect, not Disconnect.
        const canActivate = model.ConnectionState === PlasmaNM.Enums.Deactivated
            || model.ConnectionState === PlasmaNM.Enums.UnknownState
        if (!canActivate) {
            handler.deactivateConnection(model.ConnectionPath, model.DevicePath)
            // Only clear a password prompt that belongs to this same network.
            const key = root.networkKey(model)
            if (root.passwordKey.length && (root.passwordKey === key
                    || root.passwordKey === String(model.ConnectionPath || "")))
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
            root.passwordSecurityType = model.SecurityType
            if (proxyRow !== undefined && proxyRow !== null && proxyRow >= 0)
                root.setDelayUpdatesAtProxyRow(proxyRow, true)
            else
                root.setDelayUpdatesForKey(key, true)
            return
        }
        root.clearPasswordPrompt()
        root.lastActivationPath = model.ConnectionPath || model.SpecificPath || ""
        root.lastActivationAlt = model.SpecificPath || model.ConnectionPath || ""
        if (!model.Uuid) {
            if (root.isEnterpriseSecurity(model)) {
                activationError.text = i18n("This network needs enterprise login. Continue in the system password prompt, or use Advanced settings.")
                activationError.visible = true
                // Secret agent may steal Dock focus — only arm for EAP / portal.
                root.notifyForeignFocus()
            }
            handler.addAndActivateConnection(model.DevicePath, model.SpecificPath)
        } else {
            // Saved connections (incl. EAP / changed secrets) can raise the
            // system secret agent and steal Dock focus.
            root.notifyForeignFocus()
            handler.activateConnection(model.ConnectionPath, model.DevicePath, model.SpecificPath)
        }
    }

    function submitTopPassword() {
        const row = root.findRowByKeyInModel(connectionModel, root.passwordKey)
        if (row < 0)
            return
        const idx = connectionModel.index(row, 0)
        const model = {
            DevicePath: connectionModel.data(idx, PlasmaNM.NetworkModel.DevicePathRole),
            SpecificPath: connectionModel.data(idx, PlasmaNM.NetworkModel.SpecificPathRole),
            ConnectionPath: connectionModel.data(idx, PlasmaNM.NetworkModel.ConnectionPathRole),
            SecurityType: connectionModel.data(idx, PlasmaNM.NetworkModel.SecurityTypeRole)
        }
        root.submitPassword(model, root.passwordDraft)
    }

    function submitPassword(model, password) {
        // Do not trim: WPA passphrases may include leading/trailing spaces.
        // Always prefer passwordDraft so top-bar and in-row Join stay consistent.
        if (root.joinInFlight || root.promptActivating)
            return
        const value = (password !== undefined && password !== null && String(password).length)
            ? String(password)
            : (root.passwordDraft || "")
        if (!value.length)
            return
        if (!root.passwordValidatorRegex.test(value))
            return
        activationError.visible = false
        activationError.text = ""
        const key = root.networkKey(model)
        root.lastActivationPath = model.ConnectionPath || model.SpecificPath || key
        root.lastActivationAlt = model.SpecificPath || model.ConnectionPath || key
        root.joinInFlight = true
        root.promptActivating = true
        root.joinSawActivating = false
        // Stock plasma-nm releases DelayModelUpdates on submit. Keeping delay
        // through Activating queues all role updates so Activated never emits
        // dataChanged — prompt/joinInFlight stick forever after a successful join.
        if (key)
            root.setDelayUpdatesForKey(key, false)
        root.clearAllDelayFlags()
        // Inline PSK stays in-Dock; do not arm foreign focus (kills click-away).
        handler.addAndActivateConnection(model.DevicePath, model.SpecificPath, value)
        // Keep the prompt visible until Activated or connectionActivationFailed.
        if (key && root.passwordKey !== key)
            root.passwordKey = key
        root.passwordDraft = value
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Information
        visible: networkStatus.connectivity === NMQt.NetworkManager.Portal
        text: i18n("You need to log in to this network")
        actions: [
            Kirigami.Action {
                text: i18nc("@action:button", "Log in")
                enabled: !!(networkStatus.networkCheckUrl && String(networkStatus.networkCheckUrl).length)
                onTriggered: {
                    const url = networkStatus.networkCheckUrl
                    if (url && String(url).length) {
                        root.notifyForeignFocus()
                        Qt.openUrlExternally(url)
                    } else {
                        activationError.text = i18n("No captive-portal URL is available yet. Try Advanced network settings.")
                        activationError.visible = true
                    }
                }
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

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Warning
        visible: root.forgetOpen
        text: i18nc("@info", "Forget the connection “%1”?", root.forgetName)
        actions: [
            Kirigami.Action {
                text: i18nc("@action:button", "Forget")
                onTriggered: root.confirmForget()
            },
            Kirigami.Action {
                text: i18nc("@action:button", "Cancel")
                onTriggered: root.cancelForget()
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
            text: i18n("Wi-Fi")
            onToggled: {
                handler.enableWireless(checked)
                Qt.callLater(enabledConnections.rebindWifi)
            }
        }

        PlasmaComponents3.Switch {
            id: wwanSwitch
            visible: availableDevices.modemDeviceAvailable
            enabled: root.wwanAdministrativelyEnabled
            checked: root.wwanAdministrativelyEnabled && enabledConnections.wwanEnabled
            text: i18n("Mobile")
            onToggled: {
                handler.enableWwan(checked)
                Qt.callLater(enabledConnections.rebindWwan)
            }
        }

        PlasmaComponents3.Switch {
            id: airplaneSwitch
            visible: root.airplaneAvailable
            checked: PlasmaNM.Configuration.airplaneModeEnabled
            text: i18n("Airplane")
            onToggled: {
                // Handler is authoritative; Configuration tracks via PlasmaNM signals.
                handler.enableAirplaneMode(checked)
                Qt.callLater(function () {
                    airplaneSwitch.checked = Qt.binding(() => PlasmaNM.Configuration.airplaneModeEnabled)
                    enabledConnections.rebindWifi()
                    enabledConnections.rebindWwan()
                })
            }
        }

        Item { Layout.fillWidth: true }

        PlasmaComponents3.ToolButton {
            icon.name: handler.scanning ? "view-refresh" : "network-wireless-symbolic"
            text: i18n("Scan")
            display: PlasmaComponents3.AbstractButton.TextBesideIcon
            // Never scan while prompting or joining — row churn clears the prompt.
            enabled: root.wifiAdministrativelyEnabled
                     && enabledConnections.wirelessEnabled
                     && !connectionModel.delayModelUpdates
                     && !root.joinInFlight
                     && !root.passwordKey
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
    }

    Connections {
        target: connectionModel
        function onRowsRemoved() { root.ensurePasswordPromptVisible() }
        function onModelReset() { root.ensurePasswordPromptVisible() }
        function onDataChanged() {
            // Only clear after a successful join (Activated). Activating must keep
            // the prompt so a wrong password can be retried after failure.
            if (!root.passwordKey)
                return
            const row = root.findRowByKeyInModel(connectionModel, root.passwordKey)
            if (row < 0)
                return
            const idx = connectionModel.index(row, 0)
            const state = connectionModel.data(idx, PlasmaNM.NetworkModel.ConnectionStateRole)
            // Keep reactive join guard in sync (enabled{} does not rebind on dataChanged).
            if (state === PlasmaNM.Enums.Activating) {
                root.joinSawActivating = true
                root.promptActivating = true
            } else {
                root.promptActivating = false
            }
            if (state === PlasmaNM.Enums.Activated) {
                root.clearPasswordPrompt()
            } else if (state === PlasmaNM.Enums.Deactivated && root.joinInFlight
                       && root.joinSawActivating) {
                // Activation ended without Activated after we saw Activating;
                // failure signal may already have cleared joinInFlight.
                root.joinInFlight = false
                root.promptActivating = false
            }
            // When ConnectionPath appears for an unsaved AP, record it for fail match.
            const connPath = String(connectionModel.data(idx, PlasmaNM.NetworkModel.ConnectionPathRole) || "")
            if (connPath.length && root.joinInFlight) {
                if (root.lastActivationPath !== connPath && root.lastActivationAlt !== connPath)
                    root.lastActivationAlt = connPath
            }
        }
    }

    // Top-level password bar so search cannot hide Cancel/Join with the row.
    // Single source of truth: passwordDraft (in-row Join must use draft too).
    RowLayout {
        visible: root.passwordKey.length > 0
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaExtras.PasswordField {
            id: topPasswordField
            Layout.fillWidth: true
            placeholderText: i18n("Password")
            text: root.passwordDraft
            validator: RegularExpressionValidator {
                regularExpression: root.passwordValidatorRegex
            }
            onTextChanged: root.passwordDraft = text
            onAccepted: {
                if (!root.joinInFlight && !root.promptActivating)
                    root.submitTopPassword()
            }
        }
        PlasmaComponents3.Button {
            text: i18n("Join")
            enabled: topPasswordField.acceptableInput
                     && !root.joinInFlight
                     && !root.promptActivating
            onClicked: root.submitTopPassword()
        }
        PlasmaComponents3.Button {
            text: i18n("Cancel")
            onClicked: root.clearPasswordPrompt()
        }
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
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: nameCol.implicitHeight

                            ColumnLayout {
                                id: nameCol
                                anchors.left: parent.left
                                anchors.right: parent.right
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

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton
                                            && model.Uuid
                                            && model.Type === PlasmaNM.Enums.Wireless) {
                                        root.openForget(model.ItemUniqueName, model.ConnectionPath)
                                        return
                                    }
                                    if (!row.deactivating)
                                        root.connectOrPrompt(model, row.index)
                                }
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
                            text: row.deactivated || model.ConnectionState === PlasmaNM.Enums.UnknownState
                                  ? i18n("Connect")
                                  : i18n("Disconnect")
                            enabled: !row.deactivating
                            onClicked: root.connectOrPrompt(model, row.index)
                        }

                        PlasmaComponents3.ToolButton {
                            visible: !!model.Uuid && model.Type === PlasmaNM.Enums.Wireless
                            icon.name: "edit-delete-remove"
                            text: i18n("Forget")
                            display: PlasmaComponents3.AbstractButton.TextBesideIcon
                            Accessible.name: i18n("Forget this network")
                            PlasmaComponents3.ToolTip { text: i18n("Forget this saved network") }
                            onClicked: {
                                root.openForget(model.ItemUniqueName, model.ConnectionPath)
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
                            onAccepted: {
                                if (!root.joinInFlight && !root.promptActivating
                                        && root.passwordValidatorRegex.test(root.passwordDraft))
                                    root.submitPassword(model, root.passwordDraft)
                            }
                            // Restore draft on recycle/show; connectOrPrompt clears it for a new network.
                            onVisibleChanged: {
                                if (visible) {
                                    text = root.passwordDraft
                                    // Don't steal focus from Search or the top password bar.
                                    if (!searchField.activeFocus && !topPasswordField.activeFocus)
                                        forceActiveFocus()
                                }
                            }
                        }

                        PlasmaComponents3.Button {
                            text: i18n("Join")
                            enabled: !row.activating
                                     && !root.joinInFlight
                                     && !root.promptActivating
                                     && root.passwordValidatorRegex.test(root.passwordDraft || "")
                            // Always submit passwordDraft so top-bar typing wins.
                            onClicked: root.submitPassword(model, root.passwordDraft)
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
                            return i18n("Wi-Fi is off")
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
