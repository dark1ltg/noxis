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
            root.shell.openAdvanced(kcmId || "kcm_kscreen")
        else
            Qt.openUrlExternally("systemsettings://" + (kcmId || "kcm_kscreen"))
    }
    readonly property color accent: "#2ecfff"

    Loader {
        id: brightnessLoader
        Layout.fillWidth: true
        active: root.panelActive
        source: Qt.resolvedUrl("BrightnessControls.qml")
        onLoaded: {
            if (item) {
                item.accent = root.accent
                item.showSectionTitle = true
                item.useDisplayLabels = true
            }
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                active = false
                brightnessFallback.active = true
            }
        }
    }

    Loader {
        id: brightnessFallback
        active: false
        Layout.fillWidth: true
        sourceComponent: PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Brightness controls unavailable (powerdevil brightness plugin missing). Use Advanced display settings.")
            color: Qt.rgba(1, 1, 1, 0.55)
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Arrangement, resolution, and scale are managed in System Settings.")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Button {
        text: i18n("Open display settings…")
        onClicked: root.openAdvanced("kcm_kscreen")
    }
}
