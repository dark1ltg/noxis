/* Pin the Noxis Side Shell window full-height to the right screen edge. */
const clients = workspace.windowList();
for (let i = 0; i < clients.length; ++i) {
    const c = clients[i];
    const cap = (c.caption || c.resourceName || "").toString();
    if (cap.indexOf("Noxis") === -1 && cap.indexOf("sideshell") === -1)
        continue;
    try {
        const area = workspace.clientArea(KWin.MaximizeArea, c);
        const w = Math.min(560, Math.floor(area.width * 0.32));
        c.frameGeometry = {
            x: area.x + area.width - w,
            y: area.y,
            width: w,
            height: area.height
        };
        c.keepAbove = true;
    } catch (e) {
        // KWin API shape differs across 5/6 — best-effort geometry.
        try {
            const area = workspace.clientArea(KWin.MaximizeArea, c.screen, c.desktop);
            const w = Math.min(560, Math.floor(area.width * 0.32));
            c.geometry = {
                x: area.x + area.width - w,
                y: area.y,
                width: w,
                height: area.height
            };
        } catch (e2) {}
    }
}
