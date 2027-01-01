import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    // Wallpaper, theme, and colorscheme still go through noxis-cc-helpers.
    property bool panelActive: true
    property var shell: null
    property var openAdvanced: function (kcmId) {
        if (root.shell && root.shell.openAdvanced)
            root.shell.openAdvanced(kcmId || "")
        else if (kcmId && kcmId.length)
            Qt.openUrlExternally("systemsettings://" + kcmId)
    }

    readonly property var wallpapers: [
        // Swatch approximates Breeze Next's deep blue so the tile matches apply.
        { name: i18n("Default"), color: "#1B3A5C", isDefault: true },
        { name: i18n("Deep teal"), color: "#0d3d3a", isDefault: false },
        { name: i18n("Dusk"), color: "#2a1f3d", isDefault: false },
        { name: i18n("Slate"), color: "#1e2430", isDefault: false },
        { name: i18n("Forest"), color: "#143028", isDefault: false },
        { name: i18n("Ember"), color: "#3a2218", isDefault: false },
        { name: i18n("Ocean"), color: "#123048", isDefault: false },
        { name: i18n("Graphite"), color: "#222528", isDefault: false }
    ]
    property int selectedWallpaper: -1
    property string selectedScheme: ""

    property string appearanceError: ""

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd === "noxis-cc-helpers colorscheme-status") {
                if (exitCode !== 0)
                    return
                const s = (stdout || "").trim()
                if (s.length)
                    root.selectedScheme = s
            } else if (cmd.indexOf("noxis-cc-helpers theme-mode ") === 0) {
                if (exitCode !== 0) {
                    root.appearanceError = i18n("Could not apply color scheme.")
                    exec.run("noxis-cc-helpers colorscheme-status")
                } else {
                    root.appearanceError = ""
                }
            } else if (cmd.indexOf("noxis-cc-helpers wallpaper-") === 0 && cmd !== "noxis-cc-helpers wallpaper-status") {
                if (exitCode !== 0) {
                    root.appearanceError = i18n("Could not apply wallpaper.")
                    exec.run("noxis-cc-helpers wallpaper-status")
                } else {
                    root.appearanceError = ""
                }
            } else if (cmd === "noxis-cc-helpers wallpaper-status") {
                if (exitCode !== 0)
                    return
                const w = (stdout || "").trim().toLowerCase()
                if (!w.length)
                    return
                if (w === "default") {
                    root.selectedWallpaper = 0
                    root.appearanceError = ""
                } else {
                    let matched = -1
                    for (let i = 1; i < root.wallpapers.length; ++i) {
                        if (root.wallpapers[i].color.toLowerCase() === w) {
                            matched = i
                            break
                        }
                    }
                    root.selectedWallpaper = matched
                    if (matched < 0 && w.length)
                        root.appearanceError = i18n("Custom wallpaper in use. Pick a swatch below or open Wallpaper settings.")
                    else if (matched >= 0)
                        root.appearanceError = ""
                }
            }
        }
    }

    function refresh() {
        exec.run("noxis-cc-helpers colorscheme-status")
        exec.run("noxis-cc-helpers wallpaper-status")
    }

    Component.onCompleted: if (root.panelActive) refresh()
    onPanelActiveChanged: if (root.panelActive) refresh()
    onVisibleChanged: if (visible && root.panelActive) refresh()

    PlasmaComponents3.Label {
        visible: root.appearanceError.length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.appearanceError
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    AccordionSection {
        title: i18n("Theme")
        expanded: false

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Breeze Dark is the Noxis default. Switches color scheme, icons, and Plasma style together.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: [
                        { label: i18n("Dark"), scheme: "BreezeDark" },
                        { label: i18n("Light"), scheme: "BreezeLight" },
                        { label: i18n("Classic"), scheme: "BreezeClassic" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 3.2
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.07)
                        border.color: root.selectedScheme === modelData.scheme ? "#2ecfff" : Qt.rgba(1, 1, 1, 0.08)
                        border.width: root.selectedScheme === modelData.scheme ? 2 : 1

                        PlasmaComponents3.Label {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: "white"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedScheme = modelData.scheme
                                exec.run("noxis-cc-helpers theme-mode " + modelData.scheme)
                            }
                        }
                    }
                }
            }
        }
    }

    AccordionSection {
        title: i18n("Window")
        expanded: false

        ColumnLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Titlebar buttons stay on the left (Noxis chrome). Use Advanced for decoration themes.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Button {
                text: i18n("Open window decorations…")
                onClicked: root.openAdvanced("kcm_kwindecoration")
            }
        }
    }

    AccordionSection {
        title: i18n("Icon")
        expanded: false

        ColumnLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("System icons follow Breeze. Change the icon theme in Advanced.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Button {
                text: i18n("Open icon settings…")
                onClicked: root.openAdvanced("kcm_icons")
            }
        }
    }

    AccordionSection {
        title: i18n("Cursor")
        expanded: false

        ColumnLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Pointer size and theme are managed in System Settings.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Button {
                text: i18n("Open cursor theme…")
                onClicked: root.openAdvanced("kcm_cursortheme")
            }
        }
    }

    AccordionSection {
        title: i18n("Wallpaper")
        expanded: true

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("Restore the default Breeze wallpaper, pick a solid color, or open Wallpaper settings.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            PlasmaComponents3.Button {
                text: i18n("Open wallpaper settings…")
                onClicked: root.openAdvanced("kcm_wallpaper")
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: root.wallpapers
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 4.5
                        radius: 8
                        color: modelData.color
                        border.color: root.selectedWallpaper === index ? "#2ecfff" : Qt.rgba(1, 1, 1, 0.10)
                        border.width: root.selectedWallpaper === index ? 2 : 1

                        PlasmaComponents3.Label {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: 8
                            text: modelData.name
                            color: "white"
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            style: Text.Outline
                            styleColor: Qt.rgba(0, 0, 0, 0.55)
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedWallpaper = index
                                if (modelData.isDefault)
                                    exec.run("noxis-cc-helpers wallpaper-default")
                                else
                                    // Quote the color: Plasma executable runs via sh -c, so
                                    // bare #RRGGBB is treated as a shell comment.
                                    exec.run("noxis-cc-helpers wallpaper-color '" + modelData.color + "'")
                            }
                        }
                    }
                }
            }
        }
    }
}
