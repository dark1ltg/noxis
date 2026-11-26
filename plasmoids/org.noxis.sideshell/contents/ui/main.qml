import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmoidItem {
    id: root

    preferredRepresentation: compactRepresentation
    fullRepresentation: fullRepresentation
    switchWidth: Kirigami.Units.gridUnit * 20
    switchHeight: Kirigami.Units.gridUnit * 28

    // Rail = only categories the plasmoid can handle (Good + Limited). Handoff is Advanced-only.
    property int currentCategory: 0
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

    compactRepresentation: PlasmaComponents3.ToolButton {
        icon.name: "preferences-system"
        text: i18n("Noxis")
        display: PlasmaComponents3.AbstractButton.IconOnly
        onClicked: root.expanded = !root.expanded
        PlasmaComponents3.ToolTip { text: i18n("Noxis Control Center") }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 28
        Layout.preferredWidth: Kirigami.Units.gridUnit * 32
        Layout.minimumHeight: Kirigami.Units.gridUnit * 34
        Layout.preferredHeight: Kirigami.Units.gridUnit * 40

        Rectangle {
            anchors.fill: parent
            radius: Kirigami.Units.largeSpacing
            color: Qt.rgba(0.08, 0.08, 0.09, 0.94)
            border.color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3.2
                    Layout.fillHeight: true
                    color: Qt.rgba(0, 0, 0, 0.28)
                    radius: Kirigami.Units.smallSpacing

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        Repeater {
                            model: root.categories
                            delegate: PlasmaComponents3.ToolButton {
                                width: Kirigami.Units.gridUnit * 2.6
                                height: width
                                icon.name: modelData.icon
                                checkable: true
                                checked: root.currentCategory === index
                                onClicked: root.currentCategory = index
                                PlasmaComponents3.ToolTip { text: modelData.name }
                                background: Rectangle {
                                    radius: Kirigami.Units.smallSpacing
                                    color: parent.checked ? Qt.rgba(0.24, 0.50, 0.96, 0.35) : "transparent"
                                    border.color: parent.checked ? Qt.rgba(0.24, 0.50, 0.96, 0.9) : "transparent"
                                    border.width: 1
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.largeSpacing

                    PlasmaComponents3.Label {
                        text: root.categories[root.currentCategory].name
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.4
                        font.bold: true
                        color: "white"
                    }

                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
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
                            return genericPage
                        }
                    }

                    // Single Advanced settings button — Limited overflow + all Handoff
                    PlasmaComponents3.Button {
                        Layout.fillWidth: true
                        text: i18n("Advanced settings…")
                        onClicked: root.openAdvanced(root.categories[root.currentCategory].kcm)
                    }
                }
            }
        }
    }

    Component { id: homePage; HomePage {} }
    Component { id: soundPage; SoundPage {} }
    Component { id: networkPage; NetworkPage {} }
    Component { id: powerPage; PowerPage {} }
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
