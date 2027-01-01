import QtQuick
import org.kde.notificationmanager as NotificationManager

// Isolated so a missing notificationmanager QML module cannot prevent Home from loading.
ToggleCard {
    id: dndCard
    anchors.fill: parent
    text: i18n("Do Not Disturb")
    iconName: "notifications-disabled"
    property color accentColor: "#2ecfff"
    accent: accentColor

    property int clockTick: 0

    NotificationManager.Settings {
        id: notifySettings
    }

    readonly property bool dndActive: {
        // Touch clockTick so an expired Until re-evaluates without a config write.
        const _tick = dndCard.clockTick
        if (notifySettings.notificationsInhibitedByApplication)
            return true
        const until = notifySettings.notificationsInhibitedUntil
        if (!until || isNaN(until.getTime()))
            return false
        return Date.now() < until.getTime()
    }

    function rebindDnd() {
        dndCard.checked = Qt.binding(() => dndCard.dndActive)
    }

    function setDoNotDisturb(enable) {
        if (enable) {
            const until = new Date()
            until.setFullYear(until.getFullYear() + 1)
            notifySettings.notificationsInhibitedUntil = until
        } else {
            notifySettings.notificationsInhibitedUntil = undefined
            notifySettings.revokeApplicationInhibitions()
            notifySettings.fullscreenFocused = false
            notifySettings.screensMirrored = false
        }
        notifySettings.save()
        Qt.callLater(dndCard.rebindDnd)
    }

    Timer {
        interval: 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: dndCard.clockTick += 1
    }

    Component.onCompleted: rebindDnd()

    Connections {
        target: notifySettings
        function onSettingsChanged() { dndCard.rebindDnd() }
        function onNotificationsInhibitedByApplicationChanged() { dndCard.rebindDnd() }
    }

    checked: dndActive
    onToggled: function(checked) {
        dndCard.setDoNotDisturb(checked)
    }
}
