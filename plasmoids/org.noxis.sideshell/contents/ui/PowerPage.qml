import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    readonly property color accent: "#2ecfff"

    Loader {
        id: powerLoader
        Layout.fillWidth: true
        active: true
        source: Qt.resolvedUrl("PowerControls.qml")
        onLoaded: {
            if (item)
                item.width = Qt.binding(() => powerLoader.width)
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                active = false
                powerFallback.active = true
            }
        }
    }

    Loader {
        id: powerFallback
        active: false
        Layout.fillWidth: true
        sourceComponent: PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Power controls unavailable (Plasma battery / powerdevil QML modules missing). Use Advanced for Powerdevil settings.")
            color: Qt.rgba(1, 1, 1, 0.55)
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }
}
