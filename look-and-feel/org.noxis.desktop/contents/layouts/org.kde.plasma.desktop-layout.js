/* Noxis Plasma 6 desktop layout: Breeze Dark wallpaper + 56px vertical left panel */
const plasma = getApiVersion(1);

const desktopsList = desktopsForActivity(currentActivity());
for (let i = 0; i < desktopsList.length; ++i) {
    const desktop = desktopsList[i];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["General"];
    desktop.writeConfig("showToolbox", false);
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/share/wallpapers/Next/");
}

const panel = new Panel();
panel.location = "left";
panel.height = Math.max(56, 2 * Math.ceil(gridUnit * 3 / 2));
panel.lengthMode = "fill";
panel.hiding = "normal";

const kickoff = panel.addWidget("org.kde.plasma.kickoff");
kickoff.currentConfigGroup = ["Shortcuts"];
kickoff.writeConfig("global", "Alt+F1");
kickoff.currentConfigGroup = ["General"];
kickoff.writeConfig("showAppsByName", true);
kickoff.writeConfig("icon", "noxis-logo");

const icontasks = panel.addWidget("org.kde.plasma.icontasks");
icontasks.currentConfigGroup = ["General"];
icontasks.writeConfig("launchers", [
    "preferred://browser",
    "applications:org.kde.dolphin.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:appgrid.desktop",
    "applications:systemsettings.desktop"
]);

panel.addWidget("org.kde.plasma.marginsseparator");
const sideshell = panel.addWidget("org.noxis.sideshell");
sideshell.currentConfigGroup = ["Shortcuts"];
sideshell.writeConfig("global", "Meta+A");
panel.addWidget("org.kde.plasma.systemtray");

const clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateFormat", "shortDate");
clock.writeConfig("showSeconds", 0);
