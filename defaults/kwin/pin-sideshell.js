/* Pin the Noxis Side Shell window full-height to the right screen edge.
 * Does not force keepAbove — that trapped users under always-on-top.
 */
const clients = workspace.windowList();
for (let i = 0; i < clients.length; ++i) {
    const c = clients[i];
    const cap = (c.caption || c.resourceName || "").toString();
    if (cap.indexOf("Noxis") === -1 && cap.indexOf("sideshell") === -1)
        continue;
    try {
        const area = workspace.clientArea(KWin.MaximizeArea, c);
        const curW = c.frameGeometry ? c.frameGeometry.width : 0;
        const w = (curW >= 420 && curW <= 700)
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
            const w = (curW >= 420 && curW <= 700)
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
