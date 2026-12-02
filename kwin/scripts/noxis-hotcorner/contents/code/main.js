/* Noxis: bottom-right hot corner -> org.noxis.SideShell.Toggle()
 * Activates /usr/bin/noxis-sideshell-dbus via session D-Bus (Plasma 6 safe;
 * KLauncher was removed in KF6) which invokes /usr/bin/noxis-hotcorner.
 */
function toggleSideShell() {
    callDBus(
        "org.noxis.SideShell",
        "/SideShell",
        "org.noxis.SideShell",
        "Toggle"
    );
}

var bottomRightEdge = (typeof KWin !== "undefined" && KWin.ElectricBottomRight !== undefined)
    ? KWin.ElectricBottomRight
    : 3;

registerScreenEdge(bottomRightEdge, toggleSideShell);
