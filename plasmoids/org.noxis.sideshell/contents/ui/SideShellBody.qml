import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

// Deepin-style control center body: content pane | right icon rail.
// Flush to the screen's right edge; only the left side is rounded.
Item {
    id: body

    // Keep Plasma/Kirigami controls legible on the dark surface even under
    // BreezeLight / BreezeClassic color schemes.
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.View
    Kirigami.Theme.backgroundColor: "#12141a"
    Kirigami.Theme.alternateBackgroundColor: "#1a1d26"
    Kirigami.Theme.textColor: "#f0f2f5"
    Kirigami.Theme.disabledTextColor: "#8a919e"
    Kirigami.Theme.highlightColor: body.accent

    property int currentCategory: 0
    property var categories: []
    property color accent: "#2ecfff"
    property color paneBg: Qt.rgba(0.07, 0.08, 0.10, 0.96)
    property color railBg: Qt.rgba(0.05, 0.06, 0.08, 0.98)
    property int leftRadius: 12
    property bool panelActive: true
    property bool showCloseButton: false
    // Keep the last page warm after first open so reopening is instant.
    property bool keepPagesWarm: false

    signal openAdvanced(string kcmId)
    signal categorySelected(int index)
    signal closeRequested()
    signal requestForeignFocus()

    focus: true
    // Keys + Shortcut both fire Cancel; guard so Esc cancels a prompt without also closing.
    property bool _handlingEscape: false

    function handleEscape() {
        if (!body.panelActive || body._handlingEscape)
            return
        body._handlingEscape = true
        try {
            const page = pageLoader.item
            // Cancel in-page prompts before closing the Dock.
            if (page) {
                if ("forgetOpen" in page && page.forgetOpen && typeof page.cancelForget === "function") {
                    page.cancelForget()
                    return
                }
                if ("passwordKey" in page && page.passwordKey && page.passwordKey.length
                        && typeof page.clearPasswordPrompt === "function") {
                    page.clearPasswordPrompt()
                    return
                }
            }
            body.closeRequested()
        } finally {
            Qt.callLater(function () { body._handlingEscape = false })
        }
    }

    // Single Esc path — Shortcut covers Cancel; avoid Keys+Shortcut double-fire.
    Shortcut {
        sequences: [StandardKey.Cancel]
        // Only while the shell is the active panel surface — never when hidden.
        enabled: body.panelActive && !body._handlingEscape
        onActivated: body.handleEscape()
    }

    onPanelActiveChanged: {
        if (panelActive) {
            body.keepPagesWarm = true
        } else {
            // Drop warm pages shortly after close so PlasmaNM and page Loaders unload.
            warmClear.restart()
        }
    }

    Timer {
        id: warmClear
        interval: 15000
        repeat: false
        onTriggered: {
            if (!body.panelActive)
                body.keepPagesWarm = false
        }
    }

    function attachShellToPage(item) {
        if (!item)
            return
        // Prefer Bindings below for shell/panelActive; still set openAdvanced
        // (function, not bindable property) and shell as a synchronous fallback
        // so the first paint after load cannot race ahead of Binding application.
        if ("shell" in item)
            item.shell = body
        if ("openAdvanced" in item)
            item.openAdvanced = function (kcmId) { body.openAdvanced(kcmId || "") }
        if ("panelActive" in item)
            item.panelActive = body.panelActive
    }

    function pageSourceFor(pageId) {
        switch (pageId) {
        case "home": return Qt.resolvedUrl("HomePage.qml")
        case "sound": return Qt.resolvedUrl("SoundPage.qml")
        case "network": return Qt.resolvedUrl("NetworkPage.qml")
        case "bluetooth": return Qt.resolvedUrl("BluetoothPage.qml")
        case "power": return Qt.resolvedUrl("PowerPage.qml")
        case "appearance": return Qt.resolvedUrl("AppearancePage.qml")
        case "display": return Qt.resolvedUrl("DisplayPage.qml")
        case "input": return Qt.resolvedUrl("InputPage.qml")
        default: return ""
        }
    }

    // Clip so the extended right radius is cut flush to the screen edge.
    Item {
        id: clipper
        anchors.fill: parent
        clip: true

        Rectangle {
            id: shell
            anchors.fill: parent
            anchors.rightMargin: -body.leftRadius
            radius: body.leftRadius
            color: body.paneBg
            border.color: Qt.rgba(1, 1, 1, 0.07)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.rightMargin: body.leftRadius
                spacing: 0

                // ——— Content pane (left of the rail) ———
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 0
                    spacing: 0

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 3.2

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.gridUnit
                            anchors.rightMargin: Kirigami.Units.smallSpacing
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: body.categories.length ? body.categories[body.currentCategory].name : ""
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.55
                                font.weight: Font.DemiBold
                                color: "white"
                                elide: Text.ElideRight
                            }

                            PlasmaComponents3.ToolButton {
                                visible: body.showCloseButton
                                icon.name: "window-close"
                                display: PlasmaComponents3.AbstractButton.IconOnly
                                text: i18n("Close")
                                onClicked: body.closeRequested()
                                PlasmaComponents3.ToolTip { text: i18n("Close (Esc)") }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.06)
                        }
                    }

                    Flickable {
                        id: pageFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        readonly property bool pageFillsViewport: pageLoader.item
                            && ("fillsViewport" in pageLoader.item)
                            && pageLoader.item.fillsViewport
                        contentHeight: pageFillsViewport ? height : pageBody.implicitHeight
                        interactive: !pageFillsViewport
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick

                        ColumnLayout {
                            id: pageBody
                            width: pageFlick.width
                            spacing: Kirigami.Units.largeSpacing

                            Binding {
                                target: pageBody
                                property: "height"
                                value: pageFlick.height
                                when: pageFlick.pageFillsViewport
                                // RestoreNothing avoids leaving a concrete height that
                                // clips following non-fillsViewport pages.
                                restoreMode: Binding.RestoreNone
                            }

                            // When leaving fillsViewport, clear any forced height.
                            Connections {
                                target: pageFlick
                                function onPageFillsViewportChanged() {
                                    if (!pageFlick.pageFillsViewport)
                                        pageBody.height = undefined
                                }
                            }

                            Loader {
                                id: pageLoader
                                Layout.fillWidth: true
                                Layout.fillHeight: pageFlick.pageFillsViewport
                                Layout.leftMargin: Kirigami.Units.gridUnit
                                Layout.rightMargin: Kirigami.Units.gridUnit
                                Layout.topMargin: Kirigami.Units.smallSpacing
                                // Stay warm after first open; unload only when this
                                // body itself is discarded (panel inert Loader).
                                active: body.panelActive || body.keepPagesWarm
                                // ONLY use `source` — never also bind sourceComponent.
                                // Qt Loader clear()s when either changes; dual bindings
                                // blanked whole categories.
                                readonly property string pageId: body.categories.length
                                    ? body.categories[body.currentCategory].page
                                    : ""
                                source: (active && pageId.length)
                                    ? body.pageSourceFor(pageId)
                                    : ""
                                onLoaded: body.attachShellToPage(item)
                                onItemChanged: {
                                    if (item)
                                        body.attachShellToPage(item)
                                }
                                onStatusChanged: {
                                    if (status === Loader.Ready)
                                        body.attachShellToPage(item)
                                }
                            }

                            PlasmaExtras.PlaceholderMessage {
                                Layout.fillWidth: true
                                Layout.leftMargin: Kirigami.Units.gridUnit
                                Layout.rightMargin: Kirigami.Units.gridUnit
                                Layout.topMargin: Kirigami.Units.largeSpacing
                                visible: pageLoader.status === Loader.Error
                                iconName: "dialog-error"
                                text: i18n("This page failed to load")
                                explanation: i18n("Other Side Shell pages still work. Missing Plasma packages (for example plasma-nm, plasma-pa, or bluedevil) are a common cause.")
                            }

                            Binding {
                                target: pageLoader.item
                                property: "shell"
                                value: body
                                when: pageLoader.item !== null && ("shell" in pageLoader.item)
                                restoreMode: Binding.RestoreNone
                            }

                            Binding {
                                target: pageLoader.item
                                property: "panelActive"
                                value: body.panelActive
                                when: pageLoader.item !== null && ("panelActive" in pageLoader.item)
                            }

                            Binding {
                                target: pageLoader.item
                                property: "width"
                                value: pageLoader.width
                                when: pageLoader.item !== null
                            }
                            Binding {
                                target: pageLoader.item
                                property: "height"
                                value: pageLoader.height
                                when: pageLoader.item !== null && pageFlick.pageFillsViewport
                            }
                        }
                    }

                    // Footer outside the Flickable so fillsViewport pages cannot clip Advanced.
                    PlasmaComponents3.Button {
                        id: advancedBtn
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.gridUnit
                        Layout.rightMargin: Kirigami.Units.gridUnit
                        Layout.bottomMargin: Kirigami.Units.gridUnit
                        text: i18n("Advanced settings…")
                        onClicked: {
                            if (body.categories.length)
                                body.openAdvanced(body.categories[body.currentCategory].kcm || "")
                        }

                        background: Rectangle {
                            radius: 8
                            color: parent.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.06)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                        }
                        contentItem: PlasmaComponents3.Label {
                            text: parent.text
                            color: "white"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                // ——— Icon rail (far RIGHT edge, top → bottom) ———
                Rectangle {
                    id: rail
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3.6
                    Layout.fillHeight: true
                    color: body.railBg

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: Qt.rgba(1, 1, 1, 0.06)
                    }

                    Flickable {
                        anchors.fill: parent
                        contentHeight: railCol.implicitHeight + Kirigami.Units.gridUnit
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick

                        Column {
                            id: railCol
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: Kirigami.Units.largeSpacing
                            spacing: Kirigami.Units.smallSpacing + 2

                            Repeater {
                                model: body.categories
                                delegate: Item {
                                    width: Kirigami.Units.gridUnit * 2.8
                                    height: width

                                    Rectangle {
                                        id: glow
                                        anchors.centerIn: parent
                                        width: parent.width - 4
                                        height: width
                                        radius: width / 2
                                        visible: body.currentCategory === index
                                        color: "transparent"
                                        border.color: body.accent
                                        border.width: 2
                                        opacity: 0.95

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            radius: width / 2
                                            color: Qt.rgba(0.18, 0.81, 1.0, 0.18)
                                        }
                                    }

                                    PlasmaComponents3.ToolButton {
                                        anchors.centerIn: parent
                                        width: parent.width - 8
                                        height: width
                                        icon.name: modelData.icon
                                        icon.width: Kirigami.Units.gridUnit * 1.35
                                        icon.height: Kirigami.Units.gridUnit * 1.35
                                        checkable: false
                                        highlighted: body.currentCategory === index
                                        display: PlasmaComponents3.AbstractButton.IconOnly
                                        onClicked: body.categorySelected(index)
                                        PlasmaComponents3.ToolTip { text: modelData.name }

                                        background: Item {}
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
