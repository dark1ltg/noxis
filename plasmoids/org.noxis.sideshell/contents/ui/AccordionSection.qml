import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Rectangle {
    id: root

    property string title: ""
    property bool expanded: false
    default property alias contentData: contentCol.data

    Layout.fillWidth: true
    implicitHeight: headerRow.height
                   + (expanded ? contentCol.implicitHeight + Kirigami.Units.largeSpacing * 2 : 0)
    radius: 8
    color: Qt.rgba(1, 1, 1, 0.05)
    border.color: Qt.rgba(1, 1, 1, 0.06)
    border.width: 1
    clip: true

    Behavior on implicitHeight {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        MouseArea {
            id: headerRow
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2.4
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.largeSpacing
                anchors.rightMargin: Kirigami.Units.largeSpacing

                PlasmaComponents3.Label {
                    text: root.title
                    color: "white"
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.05
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Label {
                    text: root.expanded ? "▾" : "▸"
                    color: Qt.rgba(1, 1, 1, 0.55)
                    font.pixelSize: 14
                }
            }
        }

        ColumnLayout {
            id: contentCol
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: root.expanded ? Kirigami.Units.largeSpacing : 0
            visible: root.expanded
            opacity: root.expanded ? 1 : 0
            spacing: Kirigami.Units.smallSpacing

            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }
        }
    }
}
