import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    property bool panelActive: true
    readonly property color accent: "#2ecfff"

    AccordionSection {
        title: i18n("Output")
        expanded: true

        Loader {
            id: outputLoader
            Layout.fillWidth: true
            active: true
            source: Qt.resolvedUrl("SoundControls.qml")
            onLoaded: {
                if (item) {
                    item.width = Qt.binding(() => outputLoader.width)
                    item.accent = root.accent
                    item.showOutput = true
                    item.showInput = false
                    item.showConnectionStatus = true
                }
            }
            onStatusChanged: {
                if (status === Loader.Error) {
                    active = false
                    outputFallback.active = true
                }
            }
        }
        Loader {
            id: outputFallback
            active: false
            Layout.fillWidth: true
            sourceComponent: PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Volume controls unavailable (plasma-pa QML module missing). Use Advanced for audio device settings.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }
    }

    AccordionSection {
        title: i18n("Input")
        expanded: true

        Loader {
            id: inputLoader
            Layout.fillWidth: true
            active: true
            source: Qt.resolvedUrl("SoundControls.qml")
            onLoaded: {
                if (item) {
                    item.width = Qt.binding(() => inputLoader.width)
                    item.accent = root.accent
                    item.showOutput = false
                    item.showInput = true
                    item.showConnectionStatus = false
                }
            }
            onStatusChanged: {
                if (status === Loader.Error) {
                    active = false
                    inputFallback.active = true
                }
            }
        }
        Loader {
            id: inputFallback
            active: false
            Layout.fillWidth: true
            sourceComponent: PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Microphone controls unavailable (plasma-pa QML module missing). Use Advanced for audio device settings.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Uses Plasma’s Audio Volume applet backend. Use Advanced for full device settings.")
        color: Qt.rgba(1, 1, 1, 0.4)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
