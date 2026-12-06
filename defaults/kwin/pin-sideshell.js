/* Pin the Noxis Side Shell window full-height to the right screen edge.
 * Does not force keepAbove — that trapped users under always-on-top.
 */
function matchesSideshell(c) {
    const resName = (c.resourceName || "").toString().toLowerCase();
    const resClass = (c.resourceClass || "").toString().toLowerCase();
    const caption = (c.caption || "").toString().toLowerCase();
    const desk = (c.desktopFileName || c.desktopFile || "").toString().toLowerCase();
    const isWindowed = resName === "plasmawindowed"
        || resClass === "plasmawindowed"
        || resName === "org.kde.plasmawindowed"
        || resClass === "org.kde.plasmawindowed";
    if (!isWindowed)
        return false;
    // Prefer stable ids over English caption (translations break "Noxis Side Shell").
    if (desk.indexOf("noxis-sideshell") !== -1 || desk.indexOf("org.noxis.sideshell") !== -1)
        return true;
    if (resName.indexOf("sideshell") !== -1 || resClass.indexOf("sideshell") !== -1)
        return true;
    if (caption.indexOf("org.noxis.sideshell") !== -1 || caption.indexOf("noxis side shell") !== -1)
        return true;
    // Last resort: plasmawindowed with Noxis in the title (legacy).
    if (caption.indexOf("noxis") !== -1 && caption.indexOf("shell") !== -1)
        return true;
    return false;
}

const clients = workspace.windowList();
for (let i = 0; i < clients.length; ++i) {
    const c = clients[i];
    if (!matchesSideshell(c))
        continue;
    try {
        const area = workspace.clientArea(KWin.MaximizeArea, c);
        const curW = c.frameGeometry ? c.frameGeometry.width : 0;
        const w = (curW >= 320 && curW <= 700)
            ? curW
            : Math.min(612, Math.floor(area.width * 0.32));
        c.frameGeometry = {
            x: area.x + area.width - w,
            y: area.y,
            width: w,
            height: area.height
        };
    } catch (e) {
        try {
            const area = workspace.clientArea(KWin.MaximizeArea, c.screen, c.desktop);
            const curW = c.geometry ? c.geometry.width : 0;
            const w = (curW >= 320 && curW <= 700)
                ? curW
                : Math.min(612, Math.floor(area.width * 0.32));
            c.geometry = {
                x: area.x + area.width - w,
                y: area.y,
                width: w,
                height: area.height
            };
        } catch (e2) {}
    }
    try {
        if (typeof workspace.activeWindow !== "undefined")
            workspace.activeWindow = c;
        else if (typeof workspace.activeClient !== "undefined")
            workspace.activeClient = c;
    } catch (e3) {}
}
