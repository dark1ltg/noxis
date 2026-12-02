import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: root
    color: "#080d16"

    property int stage

    onStageChanged: {
        if (stage >= 2) {
            introAnimation.running = true;
        }
        if (stage >= 5) {
            progressBar.width = progressTrack.width;
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        Column {
            anchors.centerIn: parent
            spacing: Kirigami.Units.gridUnit * 1.4

            Image {
                id: logo
                readonly property real size: Kirigami.Units.gridUnit * 7
                anchors.horizontalCenter: parent.horizontalCenter
                asynchronous: true
                source: "file:///usr/share/noxis/noxis-logo.svg"
                sourceSize.width: size
                sourceSize.height: size
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "NOXIS"
                color: "#f0f8ff"
                font.pixelSize: Math.round(Kirigami.Units.gridUnit * 1.9)
                font.bold: true
                font.letterSpacing: 6
            }

            Rectangle {
                id: progressTrack
                anchors.horizontalCenter: parent.horizontalCenter
                width: Kirigami.Units.gridUnit * 12
                height: 4
                radius: 2
                color: "#1a263a"
                clip: true

                Rectangle {
                    id: progressBar
                    height: parent.height
                    radius: 2
                    width: Math.max(parent.width * 0.18, parent.width * Math.min(1, Math.max(0.18, root.stage / 6)))
                    color: "#2ecfff"

                    Behavior on width {
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }

        Text {
            anchors {
                bottom: parent.bottom
                right: parent.right
                margins: Kirigami.Units.gridUnit * 1.5
            }
            color: "#7e95b8"
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.8)
            text: "Noxis 26.04.1 LTS  •  KDE Plasma 6"
        }
    }

    OpacityAnimator {
        id: introAnimation
        running: false
        target: content
        from: 0
        to: 1
        duration: 420
        easing.type: Easing.InOutQuad
    }
}
