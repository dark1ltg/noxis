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

    spacing: Kirigami.Units.smallSpacing

    AccordionSection {
        title: root.categoryName
        expanded: true

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: root.blurb !== "" ? root.blurb
                      : (root.tier === "good"
                         ? i18n("Common %1 controls. Changes apply through Plasma services.", root.categoryName)
                         : i18n("Basic %1 options live here. Use Advanced for full System Settings.", root.categoryName))
                color: Qt.rgba(1, 1, 1, 0.6)
            }

            PlasmaComponents3.Button {
                visible: root.kcmId.length > 0
                text: i18n("Open %1 settings…", root.categoryName)
                onClicked: root.openKcm(root.kcmId)
            }
        }
    }
}
