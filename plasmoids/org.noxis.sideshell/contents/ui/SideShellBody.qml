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

    signal openAdvanced(string kcmId)
    signal categorySelected(int index)
    signal closeRequested()

    focus: true
    Keys.onEscapePressed: function (event) {
        if (body.showCloseButton) {
            body.closeRequested()
            event.accepted = true
        }
    }

    Shortcut {
        sequences: [StandardKey.Cancel]
        enabled: body.showCloseButton && body.panelActive
        onActivated: body.closeRequested()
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
                        // Pages with their own list (Network) fill the viewport and scroll
                        // internally; otherwise the outer flick owns vertical scrolling.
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

                            // Prefer Binding over height: undefined — leaving Network must
                            // actually clear the explicit height or Home stays clipped.
                            Binding {
                                target: pageBody
                                property: "height"
                                value: pageFlick.height
                                when: pageFlick.pageFillsViewport
                            }

                            Loader {
                                id: pageLoader
                                Layout.fillWidth: true
                                Layout.fillHeight: pageFlick.pageFillsViewport
                                Layout.leftMargin: Kirigami.Units.gridUnit
                                Layout.rightMargin: Kirigami.Units.gridUnit
                                Layout.topMargin: Kirigami.Units.smallSpacing
                                // Unload while the shell is inactive so the unused
                                // fullRepresentation copy cannot keep PlasmaNM alive.
                                active: body.panelActive
                                // Load feature pages by URL so a broken page (e.g. missing
                                // PlasmaNM QML type) cannot make SideShellBody itself unavailable.
                                readonly property string pageId: body.categories.length
                                    ? body.categories[body.currentCategory].page
                                    : ""
                                readonly property bool isFeaturePage: pageId === "home"
                                    || pageId === "sound"
                                    || pageId === "network"
                                    || pageId === "bluetooth"
                                    || pageId === "power"
                                    || pageId === "appearance"
                                source: {
                                    if (!active || !isFeaturePage)
                                        return ""
                                    switch (pageId) {
                                    case "home": return Qt.resolvedUrl("HomePage.qml")
                                    case "sound": return Qt.resolvedUrl("SoundPage.qml")
                                    case "network": return Qt.resolvedUrl("NetworkPage.qml")
                                    case "bluetooth": return Qt.resolvedUrl("BluetoothPage.qml")
                                    case "power": return Qt.resolvedUrl("PowerPage.qml")
                                    case "appearance": return Qt.resolvedUrl("AppearancePage.qml")
                                    default: return ""
                                    }
                                }
                                // Use null (not undefined): undefined bindings may leave the
                                // previous sourceComponent in place on some Qt versions.
                                sourceComponent: (!active || isFeaturePage)
                                    ? null
                                    : (body.categories.length ? genericPage : null)
                            }

                            PlasmaExtras.PlaceholderMessage {
                                Layout.fillWidth: true
                                Layout.leftMargin: Kirigami.Units.gridUnit
                                Layout.rightMargin: Kirigami.Units.gridUnit
                                Layout.topMargin: Kirigami.Units.largeSpacing
                                visible: pageLoader.status === Loader.Error
                                iconName: "dialog-error"
                                text: i18n("This page failed to load")
                                explanation: i18n("Other Side Shell pages still work. Missing Plasma packages (for example plasma-nm) are a common cause.")
                            }

                            Binding {
                                target: pageLoader.item
                                property: "panelActive"
                                value: body.panelActive
                                when: pageLoader.item !== null && ("panelActive" in pageLoader.item)
                            }

                            // Loader does not auto-resize its item; without this, NetworkPage
                            // stays at implicit height and Layout.fillHeight is wasted.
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

                            PlasmaComponents3.Button {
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

    // Feature pages are loaded via Qt.resolvedUrl above — do not declare them as
    // typed Components here, or a single broken page makes SideShellBody unavailable.
    Component {
        id: genericPage
        GenericSettingsPage {
            categoryName: body.categories.length ? body.categories[body.currentCategory].name : ""
            kcmId: body.categories.length ? (body.categories[body.currentCategory].kcm || "") : ""
            tier: body.categories.length ? (body.categories[body.currentCategory].tier || "limited") : "limited"
            onOpenKcm: body.openAdvanced(kcmId)
        }
    }
}
