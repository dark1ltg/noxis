import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Rectangle {
    id: card

    property alias text: label.text
    property string iconName: ""
    property bool checked: false
    property color accent: "#2ecfff"
    signal toggled(bool checked)

    // Uses Item.enabled from the base type (do not redeclare).
    Layout.fillWidth: true
    Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
    radius: 10
    opacity: enabled ? 1 : 0.45
    color: checked ? Qt.rgba(0.18, 0.81, 1.0, 0.22) : Qt.rgba(1, 1, 1, 0.06)
    border.color: checked ? accent : Qt.rgba(1, 1, 1, 0.08)
    border.width: checked ? 1.5 : 1

    RowLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: card.iconName
            Layout.preferredWidth: Kirigami.Units.gridUnit * 1.4
            Layout.preferredHeight: Layout.preferredWidth
            color: card.checked ? card.accent : "white"
        }
        PlasmaComponents3.Label {
            id: label
            Layout.fillWidth: true
            color: "white"
            wrapMode: Text.WordWrap
            font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: card.enabled
        cursorShape: card.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            // Do not assign checked here — that breaks Qt.binding() from parents.
            // Callers apply optimistic state in onToggled when unbound.
            card.toggled(!card.checked)
        }
    }
}
