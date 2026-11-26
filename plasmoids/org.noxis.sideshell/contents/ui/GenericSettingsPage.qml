import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    property string categoryName: ""
    property string kcmId: ""
    property string tier: "limited"
    property string blurb: ""
    signal openKcm(string kcmId)

    spacing: Kirigami.Units.largeSpacing

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.blurb !== "" ? root.blurb
              : (root.tier === "good"
                 ? i18n("Common %1 controls. Changes apply through Plasma services.", root.categoryName)
                 : i18n("Basic %1 options here. Use Advanced for full System Settings.", root.categoryName))
        color: "white"
        opacity: 0.7
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            PlasmaComponents3.Label {
                text: root.categoryName
                color: "white"
                font.bold: true
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: root.tier === "good"
                      ? i18n("Installed options and quick controls appear here.")
                      : i18n("Limited controls appear here; Advanced opens System Settings.")
                color: "white"
                opacity: 0.5
            }
            Item { Layout.fillHeight: true }
        }
    }
}
