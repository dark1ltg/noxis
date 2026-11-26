/* Noxis: bottom-right hot corner toggles org.noxis.sideshell on the panel
 * (expanded → RightEdge Dialog). For plasmawindowed-only sessions use the
 * noxis-hotcorner CLI, which also closes/launches that instance.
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
