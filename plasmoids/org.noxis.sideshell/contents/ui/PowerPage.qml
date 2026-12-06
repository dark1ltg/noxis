import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root
    spacing: Kirigami.Units.largeSpacing

    property bool panelActive: true
    property string batteryText: i18n("Reading…")
    property string activeProfile: ""
    property bool profilesAvailable: true
    property string profileError: ""
    property var availableProfiles: []
    property bool profilesLoaded: false
    readonly property color accent: "#2ecfff"
    readonly property var profileMeta: ({
        "balanced": i18n("Balanced"),
        "performance": i18n("Performance"),
        "power-saver": i18n("Power saver")
    })

    property int profileListRetries: 0

    Timer {
        id: profileListRetry
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.panelActive && root.visible)
                exec.run("LC_ALL=C timeout 3 powerprofilesctl list")
        }
    }

    ExecHelper {
        id: exec
        onFinished: function(cmd, exitCode, stdout) {
            if (cmd.indexOf("noxis-cc-helpers power-status") !== -1) {
                if (exitCode === 124) {
                    // Transient — leave "Reading…" / prior text; refresh will retry.
                    return
                }
                if (exitCode !== 0) {
                    root.batteryText = i18n("Could not read battery status.")
                    return
                }
                const out = (stdout || "").trim()
                root.batteryText = out.length ? out : i18n("No battery info")
            } else if (cmd === "LC_ALL=C timeout 3 powerprofilesctl get") {
                if (exitCode === 124)
                    return
                if (exitCode === 0) {
                    root.profilesAvailable = true
                    root.activeProfile = (stdout || "").trim()
                } else {
                    root.profilesAvailable = false
                    root.activeProfile = ""
                    root.profileError = i18n("Power profiles unavailable on this system.")
                }
            } else if (cmd === "LC_ALL=C timeout 3 powerprofilesctl list") {
                if (exitCode === 124) {
                    // Keep profilesLoaded false so "Reading…" stays; retry a few times.
                    if (root.profileListRetries < 3) {
                        root.profileListRetries += 1
                        profileListRetry.restart()
                    } else {
                        root.profilesLoaded = true
                        root.profileError = i18n("Timed out reading power profiles.")
                    }
                    return
                }
                root.profilesLoaded = true
                root.profileListRetries = 0
                if (exitCode !== 0) {
                    root.profilesAvailable = false
                    root.availableProfiles = []
                    root.profileError = i18n("Power profiles unavailable on this system.")
                    return
                }
                const found = []
                const lines = (stdout || "").split("\n")
                for (let i = 0; i < lines.length; ++i) {
                    const m = lines[i].match(/^\s*\*?\s*(balanced|performance|power-saver)\s*:?/)
                    if (m && found.indexOf(m[1]) === -1)
                        found.push(m[1])
                }
                root.availableProfiles = found
                if (!found.length) {
                    root.profilesAvailable = false
                    root.profileError = i18n("Power profiles unavailable on this system.")
                }
            } else if (cmd.indexOf("LC_ALL=C timeout 3 powerprofilesctl set ") === 0) {
                if (exitCode === 124) {
                    exec.run("LC_ALL=C timeout 3 powerprofilesctl get")
                    return
                }
                if (exitCode !== 0) {
                    const requested = cmd.replace("LC_ALL=C timeout 3 powerprofilesctl set ", "").trim()
                    root.profileError = i18n("Could not switch to %1 profile.", requested)
                } else {
                    root.profileError = ""
                }
                exec.run("LC_ALL=C timeout 3 powerprofilesctl get")
            }
        }
    }

    function refresh() {
        root.profileError = ""
        root.profilesLoaded = false
        root.profileListRetries = 0
        exec.run("timeout 3 noxis-cc-helpers power-status")
        exec.run("LC_ALL=C timeout 3 powerprofilesctl list")
        exec.run("LC_ALL=C timeout 3 powerprofilesctl get")
    }

    Component.onCompleted: if (root.panelActive) refresh()
    onPanelActiveChanged: if (root.panelActive) refresh()
    onVisibleChanged: if (visible && root.panelActive) refresh()

    PlasmaComponents3.Label {
        text: i18n("Battery")
        color: "white"
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 6
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true
        PlasmaComponents3.Label {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            wrapMode: Text.WordWrap
            text: root.batteryText
            color: "white"
        }
    }

    PlasmaComponents3.Label {
        text: i18n("Power profile")
        color: "white"
        font.bold: true
    }

    PlasmaComponents3.Label {
        visible: !root.profilesLoaded
        Layout.fillWidth: true
        text: i18n("Reading power profiles…")
        color: Qt.rgba(1, 1, 1, 0.55)
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.profilesLoaded && root.availableProfiles.length > 0
        opacity: root.profilesAvailable ? 1.0 : 0.45
        Repeater {
            model: root.availableProfiles
            delegate: Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.6
                radius: 8
                readonly property string profileId: modelData
                color: root.activeProfile === profileId
                       ? Qt.rgba(0.18, 0.81, 1.0, 0.22)
                       : Qt.rgba(1, 1, 1, 0.07)
                border.color: root.activeProfile === profileId
                              ? root.accent
                              : Qt.rgba(1, 1, 1, 0.08)
                border.width: root.activeProfile === profileId ? 1.5 : 1

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    text: root.profileMeta[profileId] || profileId
                    color: "white"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.profilesAvailable
                    cursorShape: root.profilesAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        root.profileError = ""
                        root.activeProfile = profileId
                        exec.run("LC_ALL=C timeout 3 powerprofilesctl set " + profileId)
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: root.profileError.length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.profileError
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Profiles via powerprofilesctl when available. Use Advanced for Powerdevil settings.")
        color: "white"
        opacity: 0.45
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

}
