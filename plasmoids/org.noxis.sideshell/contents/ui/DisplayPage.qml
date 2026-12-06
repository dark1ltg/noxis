import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.brightnesscontrolplugin as Brightness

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

    Brightness.ScreenBrightnessControl {
        id: screenBrightness
        isSilent: true
    }

    PlasmaComponents3.Label {
        text: i18n("Brightness")
        color: "white"
        font.bold: true
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: screenBrightness.isBrightnessAvailable
                 && brightnessRepeater.count > 0

        Repeater {
            id: brightnessRepeater
            model: screenBrightness.displays

            delegate: RowLayout {
                required property string displayName
                required property string label
                required property int brightness
                required property int maxBrightness

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: label || displayName || i18n("Screen")
                    color: "white"
                    elide: Text.ElideRight
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                }
                PlasmaComponents3.Slider {
                    Layout.fillWidth: true
                    from: 1
                    to: Math.max(1, maxBrightness)
                    value: Math.min(Math.max(1, brightness), to)
                    onMoved: screenBrightness.setBrightness(displayName, Math.round(value))
                }
                PlasmaComponents3.Label {
                    text: maxBrightness > 0
                          ? Math.round(100 * brightness / maxBrightness) + "%"
                          : "—"
                    color: root.accent
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: !screenBrightness.isBrightnessAvailable || brightnessRepeater.count === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("No software brightness control is available on this display. Use the monitor’s own controls or Advanced display settings.")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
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

    Item { Layout.fillHeight: true }
}
