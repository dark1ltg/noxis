import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmoidItem {
    id: root

    preferredRepresentation: compactRepresentation
    fullRepresentation: fullRepresentation
    switchWidth: Kirigami.Units.gridUnit * 20
    switchHeight: Kirigami.Units.gridUnit * 28

    property int currentCategory: 0
    readonly property var categories: [
        { name: "Home", icon: "go-home", page: "home" },
        { name: "Display", icon: "preferences-desktop-display", page: "display", kcm: "kcm_kscreen" },
        { name: "Network", icon: "network-wired", page: "network", kcm: "kcm_networkmanagement" },
        { name: "Sound", icon: "audio-volume-high", page: "sound", kcm: "kcm_pulseaudio" },
        { name: "Power", icon: "battery-good", page: "power", kcm: "kcm_powerdevilprofilesconfig" },
        { name: "Appearance", icon: "preferences-desktop-theme", page: "appearance", kcm: "kcm_lookandfeel" },
        { name: "About", icon: "help-about", page: "about", kcm: "kcm_about-distro" }
    ]

    function openAdvanced(kcmId) {
        if (!kcmId)
            return
        Qt.openUrlExternally("systemsettings://" + kcmId)
    }

    compactRepresentation: PlasmaComponents3.ToolButton {
        id: compactButton
        icon.name: "preferences-system"
        text: i18n("Control Center")
        display: PlasmaComponents3.AbstractButton.IconOnly
        onClicked: root.expanded = !root.expanded
        PlasmaComponents3.ToolTip {
            text: i18n("Noxis Control Center")
        }
    }

    fullRepresentation: Item {
        id: shell
        Layout.minimumWidth: Kirigami.Units.gridUnit * 28
        Layout.preferredWidth: Kirigami.Units.gridUnit * 32
        Layout.minimumHeight: Kirigami.Units.gridUnit * 34
        Layout.preferredHeight: Kirigami.Units.gridUnit * 40

        Rectangle {
            anchors.fill: parent
            radius: Kirigami.Units.largeSpacing
            color: Qt.rgba(0.08, 0.08, 0.09, 0.92)
            border.color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: 0

                // Icon category rail (Deepin Control Center style)
                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3.2
                    Layout.fillHeight: true
                    color: Qt.rgba(0, 0, 0, 0.25)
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
                                PlasmaComponents3.ToolTip {
                                    text: modelData.name
                                }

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

                // Content pane
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    Layout.topMargin: Kirigami.Units.largeSpacing
                    Layout.bottomMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.largeSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents3.Label {
                            text: root.categories[root.currentCategory].name
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.4
                            font.bold: true
                            color: "white"
                        }
                        Item { Layout.fillWidth: true }
                        PlasmaComponents3.Button {
                            visible: root.categories[root.currentCategory].page !== "home"
                            text: i18n("Reset")
                            flat: true
                        }
                    }

                    Loader {
                        id: pageLoader
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        sourceComponent: {
                            const page = root.categories[root.currentCategory].page
                            if (page === "home")
                                return homePage
                            if (page === "sound")
                                return soundPage
                            return genericPage
                        }
                    }

                    PlasmaComponents3.Button {
                        visible: !!root.categories[root.currentCategory].kcm
                        text: i18n("Show Advanced…")
                        flat: true
                        onClicked: root.openAdvanced(root.categories[root.currentCategory].kcm)
                    }
                }
            }
        }
    }

    Component {
        id: homePage
        HomePage {}
    }

    Component {
        id: soundPage
        SoundPage {}
    }

    Component {
        id: genericPage
        GenericSettingsPage {
            categoryName: root.categories[root.currentCategory].name
            kcmId: root.categories[root.currentCategory].kcm || ""
            onOpenKcm: root.openAdvanced(kcmId)
        }
    }
}
