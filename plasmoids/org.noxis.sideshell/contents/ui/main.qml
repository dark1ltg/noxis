import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmoidItem {
    id: root

    switchWidth: Kirigami.Units.gridUnit * 22
    switchHeight: Kirigami.Units.gridUnit * 32

    // Deepin-style control center: content pane + icon rail on the RIGHT.
    // Rail = Good + Limited only. Advanced → System Settings (not on the rail).
    property int currentCategory: 0
    readonly property color accent: "#2ecfff"
    readonly property color paneBg: Qt.rgba(0.07, 0.08, 0.10, 0.96)
    readonly property color railBg: Qt.rgba(0.05, 0.06, 0.08, 0.98)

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
            Qt.openUrlExternally("systemsettings://")
    }

    // Define fullRepresentation before preferredRepresentation (Plasma 6).
    fullRepresentation: Item {
        // Tall panel like Deepin control center; content | rail
        Layout.minimumWidth: Kirigami.Units.gridUnit * 30
        Layout.preferredWidth: Kirigami.Units.gridUnit * 34
        Layout.minimumHeight: Kirigami.Units.gridUnit * 36
        Layout.preferredHeight: Kirigami.Units.gridUnit * 42

        Rectangle {
            id: shell
            anchors.fill: parent
            // Flush right-edge look: round only the left (pane) side
            radius: 12
            color: root.paneBg
            border.color: Qt.rgba(1, 1, 1, 0.07)
            border.width: 1
            clip: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ——— Content pane (left of the rail) ———
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 0
                    spacing: 0

                    // Title header
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 3.2

                        PlasmaComponents3.Label {
                            anchors.left: parent.left
                            anchors.leftMargin: Kirigami.Units.gridUnit
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.categories[root.currentCategory].name
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.55
                            font.weight: Font.DemiBold
                            color: "white"
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.06)
                        }
                    }

                    // Scrollable page body
                    Flickable {
                        id: pageFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: pageBody.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick

                        ColumnLayout {
                            id: pageBody
                            width: pageFlick.width
                            spacing: Kirigami.Units.largeSpacing

                            Loader {
                                Layout.fillWidth: true
                                Layout.leftMargin: Kirigami.Units.gridUnit
                                Layout.rightMargin: Kirigami.Units.gridUnit
                                Layout.topMargin: Kirigami.Units.smallSpacing
                                sourceComponent: {
                                    const page = root.categories[root.currentCategory].page
                                    if (page === "home")
                                        return homePage
                                    if (page === "sound")
                                        return soundPage
                                    if (page === "network")
                                        return networkPage
                                    if (page === "power")
                                        return powerPage
                                    if (page === "appearance")
                                        return appearancePage
                                    return genericPage
                                }
                            }

                            // Advanced handoff — not on the rail
                            PlasmaComponents3.Button {
                                Layout.fillWidth: true
                                Layout.leftMargin: Kirigami.Units.gridUnit
                                Layout.rightMargin: Kirigami.Units.gridUnit
                                Layout.bottomMargin: Kirigami.Units.gridUnit
                                text: i18n("Advanced settings…")
                                onClicked: root.openAdvanced(root.categories[root.currentCategory].kcm)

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

                // ——— Icon rail (RIGHT edge, top → bottom) ———
                Rectangle {
                    id: rail
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3.6
                    Layout.fillHeight: true
                    color: root.railBg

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
                                model: root.categories
                                delegate: Item {
                                    width: Kirigami.Units.gridUnit * 2.8
                                    height: width

                                    // Deepin-style circular cyan glow when selected
                                    Rectangle {
                                        id: glow
                                        anchors.centerIn: parent
                                        width: parent.width - 4
                                        height: width
                                        radius: width / 2
                                        visible: root.currentCategory === index
                                        color: "transparent"
                                        border.color: root.accent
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
                                        checkable: true
                                        checked: root.currentCategory === index
                                        display: PlasmaComponents3.AbstractButton.IconOnly
                                        onClicked: root.currentCategory = index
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

    preferredRepresentation: fullRepresentation

    compactRepresentation: PlasmaComponents3.ToolButton {
        icon.name: "preferences-system"
        text: i18n("Noxis")
        display: PlasmaComponents3.AbstractButton.IconOnly
        onClicked: root.expanded = !root.expanded
        PlasmaComponents3.ToolTip { text: i18n("Noxis Control Center") }
    }

    Component { id: homePage; HomePage {} }
    Component { id: soundPage; SoundPage {} }
    Component { id: networkPage; NetworkPage {} }
    Component { id: powerPage; PowerPage {} }
    Component { id: appearancePage; AppearancePage {} }
    Component {
        id: genericPage
        GenericSettingsPage {
            categoryName: root.categories[root.currentCategory].name
            kcmId: root.categories[root.currentCategory].kcm || ""
            tier: root.categories[root.currentCategory].tier || "limited"
            onOpenKcm: root.openAdvanced(kcmId)
        }
    }
}
