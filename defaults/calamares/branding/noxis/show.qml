import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    Timer {
        interval: 12000
        running: true
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "01-welcome-noxis.png"
        }
    }
    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "02-side-panel.png"
        }
    }
    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "03-why-appgrid.png"
        }
    }
    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "04-app-choices.png"
        }
    }
    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "05-workspace-chrome.png"
        }
    }
    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "06-apt-freedom.png"
        }
    }
    Slide {
        Image {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: - parent.y / 3.6
            height: parent.masterHeight * 0.96
            width: parent.masterWidth * 0.96
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "07-built-on-lts.png"
        }
    }
}
