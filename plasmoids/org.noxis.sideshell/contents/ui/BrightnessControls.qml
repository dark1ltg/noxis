import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.brightnesscontrolplugin as Brightness

// PowerDevil brightness plugin backend. Isolated so a missing brightness QML
// plugin cannot prevent Home/Display from loading.
ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    property color accent: "#2ecfff"
    property bool showSectionTitle: true
    property bool useDisplayLabels: true

    Brightness.ScreenBrightnessControl {
        id: screenBrightness
        isSilent: true
    }

    PlasmaComponents3.Label {
        visible: root.showSectionTitle
        text: i18n("Brightness")
        color: "white"
        font.bold: true
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: screenBrightness.isBrightnessAvailable && brightRepeater.count > 0

        Repeater {
            id: brightRepeater
            model: screenBrightness.displays

            delegate: RowLayout {
                id: brightRow
                required property string displayName
                required property string label
                required property int brightness
                required property int maxBrightness

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                function syncSlider() {
                    if (brightSlider.pressed)
                        return
                    brightSlider.syncing = true
                    brightSlider.to = Math.max(0, brightRow.maxBrightness)
                    brightSlider.value = Math.min(Math.max(0, brightRow.brightness), brightSlider.to)
                    brightSlider.syncing = false
                }

                onBrightnessChanged: syncSlider()
                onMaxBrightnessChanged: syncSlider()
                Component.onCompleted: syncSlider()

                PlasmaComponents3.Label {
                    text: root.useDisplayLabels
                          ? (label || displayName || i18n("Screen"))
                          : i18n("Brightness")
                    color: "white"
                    elide: Text.ElideRight
                    Layout.preferredWidth: Kirigami.Units.gridUnit * (root.useDisplayLabels ? 6 : 5)
                }
                PlasmaComponents3.Slider {
                    id: brightSlider
                    Layout.fillWidth: true
                    from: 0
                    to: Math.max(0, brightRow.maxBrightness)
                    property bool syncing: false
                    onMoved: {
                        if (!syncing)
                            screenBrightness.setBrightness(brightRow.displayName, Math.round(value))
                    }
                }
                PlasmaComponents3.Label {
                    text: brightSlider.to > 0
                          ? Math.round(100 * brightSlider.value / brightSlider.to) + "%"
                          : "—"
                    color: root.accent
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: !screenBrightness.isBrightnessAvailable || brightRepeater.count === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("No software brightness control is available on this display. Use the monitor’s own controls or Advanced display settings.")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
