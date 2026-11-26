# Noxis — Distro Concept Write-up (for feedback)

**Status:** Concept / planning only. Not built yet. Product name: **Noxis** (night-sky theme, same family as the **Meridian** music player default; replaces earlier working name Aurora). Looking for critique on product direction, defaults, and feasibility before implementation.

**Repo:** https://github.com/dark1ltg/noxis (private)

---

## What this is

Noxis is a **Kubuntu-based Linux remix**: same Ubuntu/`apt` roots and **KDE Plasma** desktop, with a different default look, a custom Control Center–style side panel, and a curated default application set.

It is **not** a from-scratch distro and **not** a fork of Plasma. **Design rule: use what is already in Plasma’s base system as much as possible** — stock panels, KWin, KCMs, notifications, network/audio/power services, hot corners, etc. Custom work is a thin veneer and distro policy, not a parallel desktop stack. The remix changes:

1. Desktop chrome and window behavior  
2. One custom Qt/QML side shell (Deepin Control Center–inspired, with Raven-like Home)  
3. Which apps ship by default (and which stock apps those replace)  
4. Packaging policy: APT-first base image; **no `snapd` / Snap Store / snap apps / Discover Snap integration** on the base at all; no Flatpak/AppImage preinstalled; Mint-like codecs; without Mint-style *blocking* of later Snap install

Base target: **Kubuntu 26.04 LTS** “Resolute Raccoon” (current LTS; Plasma 6 / Qt 6). Not 24.04, not interim 26.10.

---

## Why bother

Kubuntu is solid but defaults to a conventional Plasma layout (bottom panel, Firefox, LibreOffice, Discover-as-store, maximize button on the right, etc.). Noxis aims for a more **Deepin / Budgie-adjacent** daily feel while staying on Plasma and APT:

- Side-oriented shell instead of hunting through full System Settings for quick toggles  
- Left dock, macOS/Deepin-like window controls  
- Opinionated defaults (Vivaldi, Calligra, VLC, etc.) without locking users out of alternatives  

---

## Desktop experience

### Theme and fonts

- Default global theme: **Breeze Dark** (stock Plasma)  
- Fonts: **Ubuntu** for UI, **Ubuntu Mono** for monospace, **Ubuntu Medium** for window titles (Ubuntu Sans as fallback if that is the 26.04 primary face)

### Left start panel

The primary panel sits on the **left** edge (not the bottom). It holds the app launcher, running apps/tasks, tray, and a button that opens the Control Center side shell.

### Window chrome

- Titlebar buttons on the **left**: **Minimize** and **Close** only  
- **No maximize button** in the decoration  
- **Double-click the titlebar** maximizes (standard maximize), so maximize is still one gesture away  

### Side shell (Deepin-styled interaction layer — not a standalone Control Center)

One **right-hand slide-over panel** with Deepin Control Center *look*, built as a Plasma 6 QML plasmoid. **Not** a reimplemented settings product.

**Locked interaction hierarchy**

- **Category rail = only what the sidebar/plasmoid can actually handle** — no empty categories for things the widget can’t do.  
- **Good** — fully in the sidebar (Wallpaper, Appearance, Night Light, Audio, Network, Bluetooth, Notifications/DND, Power profile, Display brightness). Wallpaper/themes: **installed options only**.  
- **Limited** — partial sidebar controls; **Advanced** for the rest (Display layout, Keyboard, Mouse/touchpad, Fonts, Window behavior, Global shortcuts).  
- **Handoff** (User accounts, Firewall/security, Accessibility, Login screen, Startup/services, get-more themes/wallpapers) — **not on the rail**; reached only through the **one Advanced settings button**, which opens System Settings.  

KCMs not embedded. **Plasma stays authoritative.**

**Home (top rail) = “Raven” glanceables**: calendar, notifications, quick toggles. Other rail icons are Good/Limited only.

**Open via**: left-panel button, Meta+A / Meta+S, bottom-right hot corner.

This preserves Plasma’s functionality while giving Noxis a different way to interact with it — desktop-level customization without reinventing KDE.

---

## Packaging philosophy

| Policy | Meaning |
|--------|---------|
| APT-first base | Defaults ship as APT/`.deb` only |
| No Snap on base | **Not installed at all by default:** `snapd`, Snap Store, snap-seeded apps, Discover Snap integration / backends, and other Snap components |
| No Flatpak/AppImage on base | Runtimes/helpers/stores not preinstalled |
| No blocking | Unlike Mint: we do **not** pin/forbid Snap — users may `apt install snapd` later if they want |
| Codecs | **Mint-style media codecs** on by default (`kubuntu-restricted-extras` + GStreamer; `restricted`/`multiverse` enabled) |
| Replace narrowly | Only swap apps we’ve named; **keep every other Kubuntu default** (Dolphin, Konsole, Kate, Spectacle, Okular, Gwenview, Discover without Snap backend, etc.) |
| Reinstall OK | Stripped apps/components are absent from the image, **not** apt-pinned/forbidden |

---

## Default applications (base ISO)

### Replacements / role changes

| Role | Noxis default | Removed from base image |
|------|----------------|-------------------------|
| Web browser | **Vivaldi** | Firefox (and other seeded stock browsers) |
| Office suite | **Calligra** | LibreOffice |
| Music player | **Meridian** | Elisa (if seeded) |
| Video player | **VLC** | Dragon Player (if seeded) |
| Video editor | **Cinelerra GG Infinity** | Kdenlive (if seeded) |
| App store / “App Center” search | **AppGrid** | — (Discover **stays installed**, secondary) |
| Budgeting | **Homebank** | — (add) |
| Local `.deb` installer | **GDebi** (default for double-click `.deb`) | — (add; not Discover/Ark as primary) |
| Media codecs | Restricted extras + GStreamer | — (add) |
| File manager | **Dolphin** | unchanged (Sigma File Manager evaluated, **not** default) |

Searching “App Center” / “App Store” should land on **AppGrid**; Discover remains findable as Discover.

### Explicitly kept

Everything else Kubuntu ships by default that isn’t in the replace list — including **Dolphin** as file manager and **Discover** as an available software UI.

---

## What we are *not* doing (v1)

- Forking KWin or Plasma  
- Pixel-perfect clone of every Deepin settings page  
- Bottom dock as default (left panel stays)  
- Shipping base defaults as AppImage/Flatpak/Snap  
- Blocking Snap/Flatpak the way Mint does (we omit Snap entirely from the base — including `snapd` and Discover Snap integration — but do not forbid reinstall)  
- Replacing Dolphin with Sigma File Manager  
- Full automated ISO CI on day one (remaster scripts + docs first)  
- Using the trademarked “Kubuntu” name as the public product name without a proper rebrand

---

## Open risks (feedback especially welcome)

1. **Vivaldi, Meridian, Cinelerra GG, AppGrid packaging** — must stay APT-first. **Cinelerra GG**: official easy path is AppImage; we will **build from source and bake a Noxis Ubuntu 26.04 `.deb` into the ISO** (not ship AppImage as the default). Build/maintenance cost and dependency surface are the main risks to validate.  
2. **Settings matrix polish** — any Good/Limited/Handoff row you’d move before v1 ships?  
3. **Calligra vs LibreOffice** — Calligra is more Plasma-native; LibreOffice is what most users expect. Is the swap worth the familiarity cost?  
4. **Cinelerra GG as default video editor** — powerful but steep; is that the right default vs keeping a simpler editor or none?  
5. **Hot corner** — BR corner opening Control Center: helpful or accidental-trigger prone on multi-monitor / edge-sensitive setups?  
6. **Legal/branding** — remix naming and third-party browser/repo terms need a clean story before public ISO.

---

## Questions for reviewers

- Does the Deepin-style side shell + left panel + left window buttons feel coherent, or mismatched on Plasma?  
- Are the default app swaps (especially Vivaldi, Calligra, Cinelerra) defensible for a general-purpose desktop?  
- Is “omit Snap/Flatpak but don’t block them” the right middle ground?  
- What would you **add**, **drop**, or **keep stock** before anyone writes code?

---

## Current status

Planning complete enough to solicit feedback. **Implementation intentionally paused** until the concept is stress-tested externally.

Share this document (`docs/CONCEPT.md`) for review. Please reply with notes against the questions and risks above.
