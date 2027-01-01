import QtQuick
import org.kde.plasma.private.volume

// Isolated plasma-pa helper so missing audio support cannot unload the DND toggle.
// Mutes sink-input-by-media-role:event while DND is inhibited, matching Plasma.
QtObject {
    id: muteRoot

    property bool inhibited: false

    readonly property string notificationStreamId: "sink-input-by-media-role:event"
    property QtObject notificationStream: null
    property bool mutedByUs: false

    function applyMuteState() {
        const stream = muteRoot.notificationStream
        if (!stream)
            return
        if (muteRoot.inhibited) {
            if (!stream.muted) {
                muteRoot.mutedByUs = true
                stream.mute()
            }
        } else if (muteRoot.mutedByUs) {
            stream.unmute()
            muteRoot.mutedByUs = false
        }
    }

    onInhibitedChanged: applyMuteState()

    Instantiator {
        model: StreamRestoreModel {}
        delegate: QtObject {
            readonly property string name: Name
            readonly property bool muted: Muted

            function mute() {
                Muted = true
            }
            function unmute() {
                Muted = false
            }
        }
        onObjectAdded: (index, object) => {
            if (object.name === muteRoot.notificationStreamId) {
                muteRoot.notificationStream = object
                muteRoot.applyMuteState()
            }
        }
        onObjectRemoved: (index, object) => {
            if (muteRoot.notificationStream === object)
                muteRoot.notificationStream = null
        }
    }
}
