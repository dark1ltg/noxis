/* Noxis: bottom-right hot corner toggles the panel Control Center
 * (expanded → RightEdge Dialog). The CLI /usr/bin/noxis-hotcorner is the
 * unified entry for panel + plasmawindowed; the panel path is what the
 * Look-and-Feel layout always provides.
 */
function toggleSideShell() {
    callDBus(
        "org.kde.plasmashell",
        "/PlasmaShell",
        "org.kde.PlasmaShell",
        "evaluateScript",
        'var panelsList = panels();' +
        'for (var i = 0; i < panelsList.length; ++i) {' +
        '  var widgets = panelsList[i].widgets();' +
        '  for (var j = 0; j < widgets.length; ++j) {' +
        '    if (widgets[j].type === "org.noxis.sideshell") {' +
        '      widgets[j].expanded = !widgets[j].expanded;' +
        '      return;' +
        '    }' +
        '  }' +
        '}'
    );
}

registerScreenEdge(ElectricBottomRight, toggleSideShell);
