/* Pin the Noxis Side Shell window full-height to the right screen edge.
 * Does not force keepAbove — that trapped users under always-on-top.
 */
const clients = workspace.windowList();
for (let i = 0; i < clients.length; ++i) {
    const c = clients[i];
    const resName = (c.resourceName || "").toString().toLowerCase();
    const resClass = (c.resourceClass || "").toString().toLowerCase();
    const caption = (c.caption || "").toString();
    const isWindowed = resName === "plasmawindowed"
        || resClass === "plasmawindowed"
        || resName === "org.kde.plasmawindowed"
        || resClass === "org.kde.plasmawindowed";
    // Require sideshell in caption/class — avoid pinning unrelated Noxis windows.
    const isSideshell = caption.indexOf("Noxis Side Shell") !== -1
        || caption.toLowerCase().indexOf("org.noxis.sideshell") !== -1
        || resName.indexOf("sideshell") !== -1
        || resClass.indexOf("sideshell") !== -1;
    if (!isWindowed || !isSideshell)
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
}
