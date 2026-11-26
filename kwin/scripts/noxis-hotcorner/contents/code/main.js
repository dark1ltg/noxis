/* Noxis: bottom-right hot corner → /usr/bin/noxis-hotcorner
 * (cmd-file toggle; debounced in the shell script).
 */
function toggleSideShell() {
    // Prefer KF6 klauncher; KF5 name is tried only if the first call cannot
    // be delivered — both are fire-and-forget, so the shell debounces.
    callDBus(
        "org.kde.klauncher6",
        "/KLauncher",
        "org.kde.KLauncher",
        "exec_blind",
        "noxis-hotcorner",
        []
    );
    callDBus(
        "org.kde.klauncher5",
        "/KLauncher",
        "org.kde.KLauncher",
        "exec_blind",
        "noxis-hotcorner",
        []
    );
}

registerScreenEdge(ElectricBottomRight, toggleSideShell);
