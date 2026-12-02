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

    property int currentCategory: {
        const saved = (Plasmoid.configuration && Plasmoid.configuration.lastCategory !== undefined)
                      ? Number(Plasmoid.configuration.lastCategory)
                      : 0
        if (isNaN(saved) || saved < 0 || saved >= categories.length)
            return 0
        return saved
    }
    property bool shellOpen: false
    property bool collapsingDefaultPopup: false

    readonly property color accent: "#2ecfff"
    readonly property color paneBg: Qt.rgba(0.07, 0.08, 0.10, 0.96)
    readonly property color railBg: Qt.rgba(0.05, 0.06, 0.08, 0.98)
    readonly property int shellWidth: Kirigami.Units.gridUnit * 34

    readonly property bool standalone: {
        if (Qt.application && Qt.application.name === "plasmawindowed")
            return true
        return !Plasmoid.containment
    }
    readonly property bool inDesktop: !root.standalone && Plasmoid.formFactor === PlasmaCore.Types.Planar
    readonly property bool embeddedFull: root.standalone || root.inDesktop

    onCurrentCategoryChanged: {
        if (Plasmoid.configuration && Plasmoid.configuration.lastCategory !== root.currentCategory)
            Plasmoid.configuration.lastCategory = root.currentCategory
    }

    readonly property int shellHeight: {
        if (Plasmoid.containment && Plasmoid.containment.screenGeometry)
            return Math.max(Plasmoid.containment.screenGeometry.height, 1)
        if (typeof Screen !== "undefined" && Screen.height)
            return Screen.height
        return Kirigami.Units.gridUnit * 48
    }

    readonly property var categories: [
        { name: i18n("Home"), icon: "go-home", page: "home", tier: "good", kcm: "" },
        { name: i18n("Display"), icon: "preferences-desktop-display", page: "display", tier: "limited", kcm: "kcm_kscreen" },
        { name: i18n("Network"), icon: "network-wired", page: "network", tier: "good", kcm: "kcm_networkmanagement" },
        { name: i18n("Sound"), icon: "audio-volume-high", page: "sound", tier: "good", kcm: "kcm_pulseaudio" },
        { name: i18n("Bluetooth"), icon: "network-bluetooth", page: "bluetooth", tier: "good", kcm: "kcm_bluetooth" },
        { name: i18n("Power"), icon: "battery-good", page: "power", tier: "good", kcm: "kcm_powerdevilprofilesconfig" },
        { name: i18n("Appearance"), icon: "preferences-desktop-theme", page: "appearance", tier: "good", kcm: "kcm_lookandfeel" },
        { name: i18n("Input"), icon: "input-keyboard", page: "input", tier: "limited", kcm: "kcm_keyboard" }
    ]

    function openAdvanced(kcmId) {
        if (kcmId && kcmId.length)
            Qt.openUrlExternally("systemsettings://" + kcmId)
        else
            Qt.openUrlExternally("systemsettings://kcm_landingpage")
    }

    property double lastHideMs: 0

    function toggleShell() {
        // hideOnWindowDeactivate closes the Dialog on the same click that
        // would toggle it; swallow the immediate re-open.
        if (!root.shellOpen && Date.now() - root.lastHideMs < 300)
            return
        root.shellOpen = !root.shellOpen
    }

    function pinStandaloneWindow() {
        const win = root.Window.window
        if (!win)
            return
        const h = root.shellHeight
        const w = root.shellWidth
        win.width = w
        win.height = h
        if (typeof Screen !== "undefined" && Screen.width) {
            win.x = Screen.virtualX + Screen.width - w
            win.y = Screen.virtualY
        }
    }

    // Hot corner / Plasmoid.activated toggles `expanded`. Bridge that to our
    // RightEdge Dialog and immediately collapse the default AppletPopup.
    onExpandedChanged: {
        if (root.embeddedFull)
            return
        if (root.collapsingDefaultPopup)
            return
        if (expanded) {
            root.toggleShell()
            root.collapsingDefaultPopup = true
            Qt.callLater(function () {
                root.expanded = false
                root.collapsingDefaultPopup = false
            })
        }
    }

    onShellOpenChanged: {
        if (root.embeddedFull)
            return
        if (edgeDialog.visible !== root.shellOpen)
            edgeDialog.visible = root.shellOpen
    }

    Component.onCompleted: {
        if (root.standalone) {
            root.shellOpen = true
            Qt.callLater(root.pinStandaloneWindow)
            pinTimer.start()
        }
    }

    // Plasma 6-safe external toggle: noxis-hotcorner writes sideshell.cmd
    ExecHelper {
        id: cmdExec
        timeoutMs: 3000
        onFinished: function (cmd, exitCode, stdout) {
            if (cmd.indexOf("sideshell.cmd") === -1)
                return
            const body = (stdout || "").trim()
            if (body.indexOf("toggle") !== -1)
                root.toggleShell()
        }
    }

    Timer {
        id: cmdPoll
        interval: 500
        running: !root.embeddedFull
        repeat: true
        onTriggered: {
            if (!cmdExec.idle)
                return
            cmdExec.run("sh -c 'f=\"${XDG_RUNTIME_DIR:-/tmp}/noxis/sideshell.cmd\"; if [ -f \"$f\" ] && mv -f \"$f\" \"$f.rd\" 2>/dev/null; then cat \"$f.rd\"; rm -f \"$f.rd\"; fi'")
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
            // Stop once size settles (win.x is ignored on Wayland; KWin script handles placement).
            if (ticks >= 10)
                pinTimer.stop()
            else if (root.Window.window
                     && root.Window.window.height >= root.shellHeight - 2
                     && root.Window.window.width >= root.shellWidth - 2)
                pinTimer.stop()
        }
    }

    fullRepresentation: SideShellBody {
        id: fullShell
        Layout.preferredWidth: root.shellWidth
        Layout.preferredHeight: root.shellHeight
        Layout.minimumWidth: root.shellWidth
        Layout.minimumHeight: Math.min(root.shellHeight, Kirigami.Units.gridUnit * 20)
        width: root.shellWidth
        height: root.shellHeight
        currentCategory: root.currentCategory
        categories: root.categories
        accent: root.accent
        paneBg: root.paneBg
        railBg: root.railBg
        onCategorySelected: function (index) { root.currentCategory = index }
        onOpenAdvanced: function (kcmId) { root.openAdvanced(kcmId) }
    }

    compactRepresentation: PlasmaComponents3.ToolButton {
        id: compactBtn
        icon.name: "preferences-system"
        text: i18n("Noxis")
        display: PlasmaComponents3.AbstractButton.IconOnly
        checkable: true
        checked: root.shellOpen
        onClicked: root.toggleShell()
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
            if (!visible)
                root.lastHideMs = Date.now()
            if (root.shellOpen !== visible)
                root.shellOpen = visible
        }

        mainItem: SideShellBody {
            id: shellBody
            width: root.shellWidth
            height: root.shellHeight
            currentCategory: root.currentCategory
            categories: root.categories
            accent: root.accent
            paneBg: root.paneBg
            railBg: root.railBg
            onCategorySelected: function (index) { root.currentCategory = index }
            onOpenAdvanced: function (kcmId) { root.openAdvanced(kcmId) }
        }
    }
}
