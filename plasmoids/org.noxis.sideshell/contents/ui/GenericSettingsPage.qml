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
                      : i18n("%1 configuration is managed in System Settings. Use Advanced settings below to open it.", root.categoryName)
                color: Qt.rgba(1, 1, 1, 0.65)
            }

            PlasmaComponents3.Button {
                visible: root.kcmId.length > 0
                text: i18n("Open %1 settings…", root.categoryName)
                onClicked: root.openKcm(root.kcmId)
            }
        }
    }
}
