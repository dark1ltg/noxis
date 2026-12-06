import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmoidItem {
    id: root

    // Panel: compact icon opens RightEdge Dialog.
    // Standalone (plasmawindowed) or desktop planar widget: show body directly —
    // only plasmawindowed resizes/pins its own window (never resize the Plasma desktop!).
    preferredRepresentation: (root.standalone || root.inDesktop) ? fullRepresentation : compactRepresentation
    switchWidth: Kirigami.Units.gridUnit * 22
    switchHeight: Kirigami.Units.gridUnit * 32
    hideOnWindowDeactivate: !(root.standalone || root.inDesktop)

    property int currentCategory: 0
    property bool shellOpen: false
    property bool collapsingDefaultPopup: false
    property bool _ready: false
    // When true, Dock may lose focus (Forget UI, Advanced, portal) without auto-closing.
    property bool allowForeignFocus: false

    readonly property color accent: "#2ecfff"
    readonly property color paneBg: Qt.rgba(0.07, 0.08, 0.10, 0.96)
    readonly property color railBg: Qt.rgba(0.05, 0.06, 0.08, 0.98)

    readonly property int screenWidth: {
        if (Plasmoid.containment && Plasmoid.containment.screenGeometry)
            return Math.max(Plasmoid.containment.screenGeometry.width, 1)
        const win = root.Window.window
        if (win && win.screen && win.screen.width)
            return Math.max(win.screen.width, 1)
        if (typeof Screen !== "undefined" && Screen.width)
            return Math.max(Screen.width, 1)
        return 1920
    }

    readonly property int shellWidth: Math.min(
        Kirigami.Units.gridUnit * 34,
        Math.max(320, Math.floor(root.screenWidth * 0.9))
    )

    readonly property bool standalone: {
        if (Qt.application && Qt.application.name === "plasmawindowed")
            return true
        return !Plasmoid.containment
    }
    readonly property bool inDesktop: !root.standalone && Plasmoid.formFactor === PlasmaCore.Types.Planar
    readonly property bool embeddedFull: root.standalone || root.inDesktop

    onCurrentCategoryChanged: {
        if (root._ready && Plasmoid.configuration && Plasmoid.configuration.lastCategory !== root.currentCategory)
            Plasmoid.configuration.lastCategory = root.currentCategory
    }

    readonly property int shellHeight: {
        if (Plasmoid.containment && Plasmoid.containment.screenGeometry)
            return Math.max(Plasmoid.containment.screenGeometry.height, 1)
        const win = root.Window.window
        if (win && win.screen && win.screen.height)
            return Math.max(win.screen.height, 1)
        if (typeof Screen !== "undefined" && Screen.height)
            return Screen.height
        return Kirigami.Units.gridUnit * 48
    }

    readonly property var categories: [
        { name: i18n("Home"), icon: "go-home", page: "home", kcm: "" },
        { name: i18n("Display"), icon: "preferences-desktop-display", page: "display", kcm: "kcm_kscreen" },
        { name: i18n("Network"), icon: "network-wired", page: "network", kcm: "kcm_networkmanagement" },
        { name: i18n("Sound"), icon: "audio-volume-high", page: "sound", kcm: "kcm_pulseaudio" },
        { name: i18n("Bluetooth"), icon: "network-bluetooth", page: "bluetooth", kcm: "kcm_bluetooth" },
        { name: i18n("Power"), icon: "battery-good", page: "power", kcm: "kcm_powerdevilprofilesconfig" },
        { name: i18n("Appearance"), icon: "preferences-desktop-theme", page: "appearance", kcm: "kcm_lookandfeel" },
        { name: i18n("Input"), icon: "input-keyboard", page: "input", kcm: "kcm_keyboard" }
    ]

    // Keep Dock SideShellBody mounted briefly after close so reopen is instant
    // without constructing two permanent bodies (panel fullRep stays Loader-gated).
    property bool dockBodyWarm: false
    Timer {
        id: dockWarmClear
        interval: 15000
        repeat: false
        onTriggered: {
            if (!root.shellOpen)
                root.dockBodyWarm = false
        }
    }

    function openAdvanced(kcmId) {
        // Keep the Dock open while System Settings takes focus.
        root.armForeignFocus()
        if (kcmId && kcmId.length)
            Qt.openUrlExternally("systemsettings://" + kcmId)
        else
            Qt.openUrlExternally("systemsettings://kcm_landingpage")
    }

    function armForeignFocus() {
        root.allowForeignFocus = true
        edgeDialog.hideOnWindowDeactivate = false
        foreignFocusTimer.restart()
    }

    function clearForeignFocus() {
        root.allowForeignFocus = false
        foreignFocusTimer.stop()
        if (!root.embeddedFull)
            edgeDialog.hideOnWindowDeactivate = true
    }

    Timer {
        id: foreignFocusTimer
        // Long enough for System Settings / captive portal to stay focused.
        interval: 120000
        repeat: false
        onTriggered: root.clearForeignFocus()
    }

    // When the Dock regains focus after a foreign prompt, restore click-away dismiss.
    Connections {
        target: edgeDialog
        function onActiveChanged() {
            if (edgeDialog.active && root.allowForeignFocus)
                root.clearForeignFocus()
        }
    }

    property double lastHideMs: 0

    // guardCompactClick: only the panel icon needs deactivate+same-click swallow.
    // Meta+A / hotcorner / toggleNonce must always be able to reopen.
    // Keep the swallow short (180ms) so it does not stack with hotcorner's 300ms debounce.
    function toggleShell(guardCompactClick) {
        if (guardCompactClick && !root.shellOpen && Date.now() - root.lastHideMs < 180)
            return
        root.shellOpen = !root.shellOpen
    }

    function closeShell() {
        if (root.standalone) {
            const win = root.Window.window
            if (win)
                win.close()
            return
        }
        root.shellOpen = false
    }

    function pinStandaloneWindow() {
        const win = root.Window.window
        if (!win)
            return
        const h = root.shellHeight
        const w = root.shellWidth
        win.width = w
        win.height = h
        if (win.screen && win.screen.width) {
            win.x = win.screen.virtualX + win.screen.width - w
            win.y = win.screen.virtualY
        } else if (typeof Screen !== "undefined" && Screen.width) {
            win.x = Screen.virtualX + Screen.width - w
            win.y = Screen.virtualY
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onToggleNonceChanged() {
            if (!root._ready)
                return
            // Hotcorner path: clear compact-click swallow so reopen is never blocked.
            root.lastHideMs = 0
            // Panel Dock: toggle edge dialog.
            if (!root.embeddedFull) {
                root.toggleShell(false)
                return
            }
            // Desktop planar: close isn't meaningful (always shown). Standalone
            // windowed: toggleNonce means "close this window".
            if (root.standalone)
                root.closeShell()
        }
    }

    // Hotkey / Plasmoid.activated toggles `expanded`. Collapse immediately without
    // painting a usable fullRepresentation in panel mode (avoids empty flash).
    onExpandedChanged: {
        if (root.embeddedFull || root.collapsingDefaultPopup)
            return
        if (expanded) {
            root.collapsingDefaultPopup = true
            root.expanded = false
            Qt.callLater(function () {
                root.collapsingDefaultPopup = false
                root.toggleShell(false)
            })
        }
    }

    onShellOpenChanged: {
        if (root.embeddedFull)
            return
        if (root.shellOpen) {
            root.dockBodyWarm = true
            dockWarmClear.stop()
        } else {
            dockWarmClear.restart()
        }
        if (edgeDialog.visible !== root.shellOpen)
            edgeDialog.visible = root.shellOpen
        if (root.shellOpen) {
            root.clearForeignFocus()
            Qt.callLater(function () {
                if (edgeDialog.visible && dockBodyLoader.item) {
                    edgeDialog.requestActivate()
                    dockBodyLoader.item.forceActiveFocus()
                }
            })
        }
    }

    Component.onCompleted: {
        const saved = (Plasmoid.configuration && Plasmoid.configuration.lastCategory !== undefined)
                      ? Number(Plasmoid.configuration.lastCategory)
                      : 0
        if (!isNaN(saved) && saved >= 0 && saved < root.categories.length)
            root.currentCategory = saved
        root._ready = true
        if (root.standalone) {
            root.shellOpen = true
            Qt.callLater(root.pinStandaloneWindow)
            pinTimer.start()
        }
    }

    Timer {
        id: pinTimer
        interval: 200
        repeat: true
        triggeredOnStart: true
        property int ticks: 0
        onTriggered: {
            root.pinStandaloneWindow()
            ticks += 1
            if (ticks >= 10)
                pinTimer.stop()
            else if (root.Window.window
                     && root.Window.window.height >= root.shellHeight - 2
                     && root.Window.window.width >= root.shellWidth - 2)
                pinTimer.stop()
        }
    }

    // Panel mode: keep fullRepresentation tiny/inert so Meta+A collapse cannot
    // flash a full empty Side Shell. Only mount a SideShellBody when embedded.
    fullRepresentation: Item {
        id: fullRoot
        Layout.preferredWidth: root.embeddedFull ? root.shellWidth : Kirigami.Units.iconSizes.small
        Layout.preferredHeight: root.embeddedFull
                                ? (root.standalone ? root.shellHeight : Kirigami.Units.gridUnit * 36)
                                : Kirigami.Units.iconSizes.small
        Layout.minimumWidth: root.embeddedFull ? Kirigami.Units.gridUnit * 20 : Kirigami.Units.iconSizes.small
        Layout.minimumHeight: root.embeddedFull ? Kirigami.Units.gridUnit * 20 : Kirigami.Units.iconSizes.small
        Layout.fillWidth: root.embeddedFull && !root.standalone
        Layout.fillHeight: root.embeddedFull && !root.standalone

        Loader {
            anchors.fill: parent
            active: root.embeddedFull
            sourceComponent: SideShellBody {
                currentCategory: root.currentCategory
                categories: root.categories
                accent: root.accent
                paneBg: root.paneBg
                railBg: root.railBg
                panelActive: root.embeddedFull && root.visible
                showCloseButton: root.standalone
                onCategorySelected: function (index) { root.currentCategory = index }
                onOpenAdvanced: function (kcmId) { root.openAdvanced(kcmId) }
                onCloseRequested: root.closeShell()
                onRequestForeignFocus: root.armForeignFocus()
            }
        }
    }

    compactRepresentation: PlasmaComponents3.ToolButton {
        id: compactBtn
        icon.name: "preferences-system"
        text: i18n("Noxis")
        display: PlasmaComponents3.AbstractButton.IconOnly
        checkable: false
        highlighted: root.shellOpen
        onClicked: root.toggleShell(true)
        PlasmaComponents3.ToolTip { text: i18n("Noxis Control Center") }
    }

    PlasmaCore.Dialog {
        id: edgeDialog
        flags: Qt.WindowStaysOnTopHint
        type: PlasmaCore.Dialog.Dock
        location: PlasmaCore.Types.RightEdge
        hideOnWindowDeactivate: true
        backgroundHints: PlasmaCore.Dialog.NoBackground
        visible: false

        x: {
            const w = Math.max(edgeDialog.width, root.shellWidth)
            const containment = Plasmoid.containment
            if (containment && containment.screenGeometry) {
                const geom = containment.screenGeometry
                return geom.x + geom.width - w
            }
            if (typeof Screen !== "undefined" && Screen.width)
                return Screen.virtualX + Screen.width - w
            return 0
        }
        y: {
            const containment = Plasmoid.containment
            if (containment && containment.screenGeometry)
                return containment.screenGeometry.y
            if (typeof Screen !== "undefined")
                return Screen.virtualY
            return 0
        }

        onVisibleChanged: {
            if (root.embeddedFull)
                return
            if (!visible) {
                root.lastHideMs = Date.now()
                root.clearForeignFocus()
            }
            if (root.shellOpen !== visible)
                root.shellOpen = visible
        }

        mainItem: Loader {
            id: dockBodyLoader
            width: root.shellWidth
            height: root.shellHeight
            // Never mount the Dock body in plasmawindowed/desktop planar mode —
            // fullRepresentation already owns the live SideShellBody there.
            // Unload when idle past dockBodyWarm window so reopen stays snappy.
            active: !root.embeddedFull && (root.shellOpen || root.dockBodyWarm)
            onLoaded: {
                if (edgeDialog.visible && item) {
                    edgeDialog.requestActivate()
                    item.forceActiveFocus()
                }
            }
            sourceComponent: SideShellBody {
                width: root.shellWidth
                height: root.shellHeight
                currentCategory: root.currentCategory
                categories: root.categories
                accent: root.accent
                paneBg: root.paneBg
                railBg: root.railBg
                panelActive: edgeDialog.visible
                showCloseButton: true
                onCategorySelected: function (index) { root.currentCategory = index }
                onOpenAdvanced: function (kcmId) { root.openAdvanced(kcmId) }
                onCloseRequested: root.closeShell()
                onRequestForeignFocus: root.armForeignFocus()
            }
        }
    }

    function requestForeignFocus() {
        root.armForeignFocus()
    }
}
