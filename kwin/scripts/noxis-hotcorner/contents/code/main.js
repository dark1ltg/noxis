/* Noxis: bottom-right hot corner toggles org.noxis.sideshell.
 * The plasmoid bridges `expanded` to a full-height RightEdge Dialog slide-out.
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
