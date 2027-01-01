import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.volume

// Plasma Audio Volume applet backend (plasma-pa). Isolated so a missing
// plasma-pa QML module cannot prevent Home/Sound from loading.
// Capture-source picking skips dummy auto_null and sink monitors.
ColumnLayout {
    id: root
    spacing: Kirigami.Units.smallSpacing
    Layout.fillWidth: true

    property color accent: "#2ecfff"
    property bool showOutput: true
    property bool showInput: false
    property bool showConnectionStatus: true
    // Always allow PipeWire/Pulse boost headroom (matches previous Home/Sound UI).
    readonly property int volumeMax: 150
    readonly property bool audioReady: Context.state === Context.State.Ready
    readonly property var sink: PreferredDevice.sink
    readonly property int sourceGeneration: sourceModel.count
    readonly property var source: {
        const _gen = root.sourceGeneration
        const preferred = PreferredDevice.source
        if (root.isCaptureSource(preferred))
            return preferred
        return root.findCaptureSource()
    }
    readonly property bool sinkAvailable: audioReady && sink && sink.name !== "auto_null"
    readonly property bool sourceAvailable: audioReady && root.isCaptureSource(source)
    readonly property bool sinkWritable: sinkAvailable && sink.volumeWritable
    readonly property bool sourceWritable: sourceAvailable && source.volumeWritable

    SourceModel {
        id: sourceModel
    }

    function isCaptureSource(device) {
        if (!device)
            return false
        const name = device.name || ""
        if (name === "auto_null" || name.endsWith(".monitor"))
            return false
        const props = device.pulseProperties || device.properties || ({})
        if (props["device.class"] === "monitor")
            return false
        return true
    }

    function findCaptureSource() {
        const role = sourceModel.role ? sourceModel.role("PulseObject") : 257
        for (let i = 0; i < sourceModel.count; ++i) {
            const device = sourceModel.data(sourceModel.index(i, 0), role)
            if (root.isCaptureSource(device))
                return device
        }
        return null
    }

    function percentOf(device) {
        if (!device || VolumeInfo.normalVolume <= 0)
            return 0
        return Math.round(device.volume / VolumeInfo.normalVolume * 100)
    }

    function setPercent(device, percent) {
        if (!device || VolumeInfo.normalVolume <= 0 || !device.volumeWritable)
            return
        const clamped = Math.max(0, Math.min(root.volumeMax, Math.round(percent)))
        device.volume = Math.round(VolumeInfo.normalVolume * clamped / 100)
    }

    function applySlider(slider, device) {
        if (!slider || slider.syncing)
            return
        root.setPercent(device, slider.value)
    }

    function syncSinkSlider() {
        if (volumeSlider.pressed)
            return
        volumeSlider.syncing = true
        volumeSlider.value = Math.min(root.volumeMax, Math.max(0, root.percentOf(root.sink)))
        volumeSlider.syncing = false
    }

    function syncSourceSlider() {
        if (!root.showInput || micSlider.pressed)
            return
        micSlider.syncing = true
        micSlider.value = Math.min(root.volumeMax, Math.max(0, root.percentOf(root.source)))
        micSlider.syncing = false
    }

    function syncSinkMute() {
        muteBox.syncing = true
        muteBox.checked = !!(root.sink && root.sink.muted)
        muteBox.syncing = false
    }

    function syncSourceMute() {
        if (!root.showInput)
            return
        micSwitch.syncing = true
        micSwitch.checked = !!(root.source && !root.source.muted)
        micSwitch.syncing = false
    }

    onSinkChanged: {
        syncSinkSlider()
        syncSinkMute()
    }
    onSourceChanged: {
        syncSourceSlider()
        syncSourceMute()
    }
    onSinkAvailableChanged: {
        syncSinkSlider()
        syncSinkMute()
    }
    onSourceAvailableChanged: {
        syncSourceSlider()
        syncSourceMute()
    }
    Component.onCompleted: {
        syncSinkSlider()
        syncSinkMute()
        syncSourceSlider()
        syncSourceMute()
    }

    Connections {
        target: root.sink
        function onVolumeChanged() { root.syncSinkSlider() }
        function onMutedChanged() { root.syncSinkMute() }
        function onVolumeWritableChanged() { root.syncSinkSlider() }
    }
    Connections {
        target: root.source
        function onVolumeChanged() { root.syncSourceSlider() }
        function onMutedChanged() { root.syncSourceMute() }
        function onVolumeWritableChanged() { root.syncSourceSlider() }
    }

    PlasmaComponents3.Label {
        visible: (!root.audioReady && root.showConnectionStatus)
                 || (root.audioReady && root.showOutput && !root.sinkAvailable)
                 || (root.audioReady && root.showInput && !root.showOutput && !root.sourceAvailable)
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: {
            if (!root.audioReady) {
                return Context.autoConnecting
                       ? i18n("Connecting to the sound service…")
                       : i18n("Audio unavailable")
            }
            if (root.showOutput && !root.sinkAvailable)
                return i18n("No output device is available.")
            return i18n("No input device is available.")
        }
        color: "#ff9e80"
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    PlasmaComponents3.Button {
        visible: root.showConnectionStatus && !root.audioReady && !Context.autoConnecting
        text: i18n("Retry")
        onClicked: Context.reconnectDaemon()
    }

    RowLayout {
        visible: root.showOutput
        Layout.fillWidth: true
        enabled: root.sinkAvailable
        PlasmaComponents3.Label {
            text: i18n("Volume")
            color: "white"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
        }
        PlasmaComponents3.Slider {
            id: volumeSlider
            Layout.fillWidth: true
            from: 0
            to: root.volumeMax
            value: 0
            enabled: root.sinkWritable
            property bool syncing: false
            onMoved: root.applySlider(volumeSlider, root.sink)
            onValueChanged: {
                if (!pressed)
                    root.applySlider(volumeSlider, root.sink)
            }
        }
        PlasmaComponents3.Label {
            text: Math.round(volumeSlider.value) + "%"
            color: root.accent
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
            horizontalAlignment: Text.AlignRight
        }
    }

    PlasmaComponents3.CheckBox {
        id: muteBox
        visible: root.showOutput
        text: i18n("Mute")
        enabled: root.sinkAvailable
        property bool syncing: false
        onToggled: {
            if (syncing || !root.sink)
                return
            root.sink.muted = checked
        }
    }

    ColumnLayout {
        visible: root.showInput
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Uses a real capture source, skipping sink monitors. Pick a specific mic in Advanced.")
            color: Qt.rgba(1, 1, 1, 0.45)
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Switch {
                id: micSwitch
                checked: false
                enabled: root.sourceAvailable
                property bool syncing: false
                onToggled: {
                    if (syncing || !root.source)
                        return
                    root.source.muted = !checked
                }
            }
            PlasmaComponents3.Label { text: i18n("Microphone"); color: "white" }
        }

        RowLayout {
            Layout.fillWidth: true
            enabled: root.sourceAvailable
            PlasmaComponents3.Label {
                text: i18n("Input volume")
                color: "white"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
            }
            PlasmaComponents3.Slider {
                id: micSlider
                Layout.fillWidth: true
                from: 0
                to: root.volumeMax
                value: 0
                enabled: root.sourceWritable
                property bool syncing: false
                onMoved: root.applySlider(micSlider, root.source)
                onValueChanged: {
                    if (!pressed)
                        root.applySlider(micSlider, root.source)
                }
            }
            PlasmaComponents3.Label {
                text: Math.round(micSlider.value) + "%"
                color: root.accent
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
