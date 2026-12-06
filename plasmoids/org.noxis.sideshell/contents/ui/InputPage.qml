import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing
    property bool panelActive: true
    property var shell: null
    property var openAdvanced: function (kcmId) {
        if (root.shell && root.shell.openAdvanced)
            root.shell.openAdvanced(kcmId || "kcm_keyboard")
        else
            Qt.openUrlExternally("systemsettings://" + (kcmId || "kcm_keyboard"))
    }

    GenericSettingsPage {
        Layout.fillWidth: true
        categoryName: i18n("Input")
        kcmId: "kcm_keyboard"
        tier: "limited"
        blurb: i18n("Keyboard layouts, shortcuts, and mouse/touchpad options are managed in System Settings. Use Advanced settings below to open them.")
        onOpenKcm: function (id) { root.openAdvanced(id) }
    }

    Item { Layout.fillHeight: true }
}
