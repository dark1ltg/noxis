import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing

    readonly property var wallpapers: [
        { name: "Default", color: "#1a2744" },
        { name: "Deep teal", color: "#0d3d3a" },
        { name: "Dusk", color: "#2a1f3d" },
        { name: "Slate", color: "#1e2430" },
        { name: "Forest", color: "#143028" },
        { name: "Ember", color: "#3a2218" },
        { name: "Ocean", color: "#123048" },
        { name: "Graphite", color: "#222528" }
    ]
    property int selectedWallpaper: 0

    ExecHelper {
        id: exec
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
                text: i18n("Breeze Dark is the Noxis default. Open Advanced for full Global Theme options.")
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
                        { label: i18n("Auto"), scheme: "" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 3.2
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.07)
                        border.color: index === 0 ? "#2ecfff" : Qt.rgba(1, 1, 1, 0.08)
                        border.width: index === 0 ? 2 : 1

                        PlasmaComponents3.Label {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: "white"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.scheme.length)
                                    exec.run("plasma-apply-colorscheme " + modelData.scheme)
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
                onClicked: Qt.openUrlExternally("systemsettings://kcm_kwindecoration")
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
                onClicked: Qt.openUrlExternally("systemsettings://kcm_icons")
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
                onClicked: Qt.openUrlExternally("systemsettings://kcm_cursortheme")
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
                text: i18n("Quick solid colors. Use Advanced to pick an image wallpaper.")
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                                // Apply solid-color wallpaper via plasmashell scripting.
                                const color = modelData.color
                                const js =
                                    "var d=desktops()[0]; if(d){" +
                                    "d.wallpaperPlugin='org.kde.color';" +
                                    "d.currentConfigGroup=['Wallpaper','org.kde.color','General'];" +
                                    "d.writeConfig('Color','" + color + "');}"
                                // executable engine does not spawn a shell — use sh -c for quoting.
                                exec.run("sh -c " + JSON.stringify(
                                    "qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript " +
                                    JSON.stringify(js)
                                ))
                            }
                        }
                    }
                }
            }
        }
    }
}
