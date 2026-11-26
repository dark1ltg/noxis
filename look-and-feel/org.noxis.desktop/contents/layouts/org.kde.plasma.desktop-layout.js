var plasma = getApiVersion(1);

var layout = {
    "desktops": [{
        "applets": [],
        "config": {
            "/": {
                "ItemGeometriesHorizontal": "",
                "formfactor": "0"
            },
            "/General": {
                "showToolbox": "false"
            },
            "/Wallpaper/org.kde.image/General": {
                "Image": "file:///usr/share/wallpapers/Next/"
            }
        },
        "wallpaperPlugin": "org.kde.image"
    }],
    "panels": [{
        "alignment": "center",
        "applets": [
            { "plugin": "org.kde.plasma.kickoff" },
            { "plugin": "org.kde.plasma.icontasks" },
            { "plugin": "org.kde.plasma.marginsseparator" },
            { "plugin": "org.noxis.sideshell" },
            { "plugin": "org.kde.plasma.systemtray" },
            { "plugin": "org.kde.plasma.digitalclock" }
        ],
        "config": {
            "/": {
                "formfactor": "3",
                "lengthMode": "fill",
                "location": "left",
                "thickness": "56"
            }
        },
        "height": 2.5,
        "hiding": "normal",
        "location": "left",
        "maximumLength": null,
        "minimumLength": null,
        "offset": null
    }],
    "serializationFormatVersion": "1"
};

plasma.loadSerializedLayout(layout);
