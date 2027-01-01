import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    readonly property bool fillsViewport: true
    readonly property color accent: "#2ecfff"

    Loader {
        id: bluetoothLoader
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: root.panelActive
        source: Qt.resolvedUrl("BluetoothControls.qml")
        onLoaded: {
            if (!item)
                return
            item.width = Qt.binding(() => bluetoothLoader.width)
            item.height = Qt.binding(() => bluetoothLoader.height)
            if ("panelActive" in item)
                item.panelActive = Qt.binding(() => root.panelActive)
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                active = false
                bluetoothFallback.active = true
            }
        }
    }

    Loader {
        id: bluetoothFallback
        active: false
        Layout.fillWidth: true
        sourceComponent: PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Bluetooth controls unavailable (BlueDevil / BluezQt QML modules missing). Use Advanced to pair devices.")
            color: Qt.rgba(1, 1, 1, 0.55)
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }
}
