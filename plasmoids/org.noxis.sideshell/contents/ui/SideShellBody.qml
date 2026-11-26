import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// Deepin-style control center body: content pane | right icon rail.
// Flush to the screen's right edge; only the left side is rounded.
Item {
    id: body

    property int currentCategory: 0
    property var categories: []
    property color accent: "#2ecfff"
    property color paneBg: Qt.rgba(0.07, 0.08, 0.10, 0.96)
    property color railBg: Qt.rgba(0.05, 0.06, 0.08, 0.98)
    property int leftRadius: 12

    signal openAdvanced(string kcmId)
    signal categorySelected(int index)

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

                        PlasmaComponents3.Label {
                            anchors.left: parent.left
                            anchors.leftMargin: Kirigami.Units.gridUnit
                            anchors.verticalCenter: parent.verticalCenter
                            text: body.categories.length ? body.categories[body.currentCategory].name : ""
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
                                    if (!body.categories.length)
                                        return null
                                    const page = body.categories[body.currentCategory].page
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
                                        checkable: true
                                        checked: body.currentCategory === index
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

    Component { id: homePage; HomePage {} }
    Component { id: soundPage; SoundPage {} }
    Component { id: networkPage; NetworkPage {} }
    Component { id: powerPage; PowerPage {} }
    Component { id: appearancePage; AppearancePage {} }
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
