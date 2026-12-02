# Noxis — Product Write-up & Design Architecture

**Release baseline:** **Noxis 26.04.1 LTS** (packaging `0.2.7`, built on Kubuntu 26.04.1 LTS "Resolute Raccoon" / KDE Plasma 6 Wayland).  
**Product family:** Night-sky aesthetic shared with **Meridian**, Noxis's bundled music player.

---

## 1. Product Vision

**Noxis** is an opinionated, **APT-first KDE Plasma 6 desktop distribution** derived from **Kubuntu 26.04 LTS**. It is built for people who want the reliability, hardware support, and sheer capability of Ubuntu LTS + KDE Plasma — without Plasma's cluttered default layout, without digging through deep multi-level System Settings windows for everyday toggles, and without a Snap-heavy base image.

Noxis is **not** a from-scratch Linux distribution and **not** a fork of KDE Plasma or KWin. Its core engineering rule is **Plasma-first restraint**:

> Use Plasma's native services — KWin Wayland, PipeWire, NetworkManager, PowerProfiles, KScreen, Plasma notifications, and System Settings KCMs — as the single source of truth. Custom work lives strictly in a thin desktop veneer, cohesive branding, and disciplined packaging policy.

What Noxis changes is deliberate and focused:

1. **Spatial desktop ergonomics** — a compact 56px left panel paired with distraction-free left-side window controls (Minimize & Close only; double-click titlebar to maximize).
2. **One custom Qt 6 / QML Side Shell (`org.noxis.sideshell`)** — a Deepin-inspired right-edge Control Center with a Raven-style Home view that acts as a fast, everyday interaction layer over stock Plasma services.
3. **APT-first packaging without lock-in** — zero `snapd`, Snap Store, Discover Snap backend, Flatpak, or AppImage helpers on the base image, paired with out-of-the-box restricted media codecs and **zero Mint-style APT blocking**.
4. **A curated native `.deb` application suite** — Vivaldi, AppGrid, Meridian, Cinelerra-GG 5.1 Infinity, Calligra, VLC, HomeBank, and GDebi, while preserving Dolphin and core Plasma utilities.
5. **End-to-end visual identity** — cohesive Noxis design from GRUB and animated Plymouth boot splash through SDDM, the live Welcome prompt, Calamares installer & slideshow, KSplash, and Breeze Dark + Ubuntu typography.

---

## 2. Desktop Experience & Spatial Ergonomics

![Noxis Desktop with 56px left panel, Dolphin left-only window controls, and the open Noxis Side Shell](screenshots/03-desktop-sideshell.png)

### Visual Language & Typography

- **Theme:** Stock **Breeze Dark** with Noxis's deep night-sky accent palette and custom wallpaper — staying 100% compatible with upstream Plasma updates and Qt/GTK theming.
- **Typography:** **Ubuntu** for UI chrome, **Ubuntu Medium** for window titles, and **Ubuntu Mono** for terminals and code.

### 56px Left Start Panel

Instead of a traditional bottom bar that eats vertical space on 16:9 and 16:10 screens, Noxis anchors a single **56px vertical panel on the left edge**. From top to bottom it holds:

- The **Noxis Kickoff launcher** (`Alt+F1`)
- Pinned & active **grouped icon-only tasks** (Vivaldi, AppGrid, Dolphin, Meridian, Konsole, Discover, Cinelerra-GG)
- System tray, vertical-friendly digital clock, and the **Side Shell** toggle button

### Minimalist Window Chrome

- Window buttons sit on the **left** edge and show **Minimize** and **Close** only.
- **No maximize button** appears in the titlebar decoration — reducing visual noise and accidental clicks while keeping maximize one effortless gesture away via **double-clicking any titlebar** (or standard KWin edge-snapping / shortcuts).

---

## 3. The Noxis Side Shell (`org.noxis.sideshell`)

Most Linux desktops force a binary choice: either tiny disconnected tray popups, or opening a heavy full-screen Settings app just to switch an audio output, toggle Night Light, check Wi-Fi, or adjust power profiles.

Noxis introduces a **full-height right-edge slide-over Control Center** built as a native Plasma 6 QML plasmoid (`PlasmaCore.Dialog.Dock` on Wayland, zero polling, D-Bus activatable via `org.noxis.SideShell`).

### Triggering the Side Shell

- **Bottom-right hot corner** (`noxis-hotcorner` KWin 6 script on `KWin.ElectricBottomRight`) — while keeping Plasma's top-left **Overview** hot corner untouched.
- **Global shortcut:** `Meta+A`
- **Panel button:** Dedicated toggle icon on the left panel.

### Locked Interaction Hierarchy (Good / Limited / Handoff)

The Side Shell intentionally refuses to reimplement all of KDE System Settings. Every control follows a strict three-tier discipline so there are never broken stubs or empty categories:

| Tier | Where it lives | What it covers |
|------|----------------|----------------|
| **Home (Raven glanceables)** | Top rail icon | Clock & date, live Sound & Brightness sliders, quick toggles (**Do Not Disturb**, **Night Light**, **Bluetooth**), active notification feed |
| **Good (complete in-rail)** | Dedicated rail pages | **Sound** (volume, mic, devices), **Network** (Wi-Fi/Ethernet status & scan), **Bluetooth**, **Power** (battery readout & power profiles), **Appearance** (installed Breeze themes & wallpapers), **Display** (brightness & quick display settings), **About** |
| **Limited (essentials + handoff)** | Focused rail page + KCM button | **Keyboard** & quick layout/input actions with direct handoff to the relevant KCM |
| **Handoff (full Plasma power)** | Single **Advanced Settings** button | User accounts, firewall/security, accessibility, SDDM login, startup services, "Get New Themes/Wallpapers", and deep KWin tuning — opens stock **Plasma System Settings** directly |

**Plasma always stays authoritative.** Any toggle made in the Side Shell writes to the real Plasma/KWin/PipeWire/NetworkManager/UPower backend immediately.

---

## 4. Packaging Philosophy: APT-First, Zero Snap — Zero Blocking

![AppGrid software center and Konsole verifying zero Snap and native packages](screenshots/04-appgrid-and-chrome.png)

| Policy | Implementation in Noxis |
|--------|-------------------------|
| **APT-first base** | Every preinstalled application ships as a genuine `.deb` package managed by `apt`/`dpkg`. |
| **No Snap stack on base** | `snapd`, `snap-store`, snap-seeded browsers/apps, and `plasma-discover-backend-snap` are completely purged from the image. |
| **No Flatpak / AppImage helpers on base** | `flatpak`, `plasma-discover-backend-flatpak`, and `appimagelauncher` are omitted from the base ISO. |
| **No blocking or APT-pinning** | Unlike Linux Mint, Noxis does **not** place `Pin-Priority: -1` bans on `snapd` or `flatpak`. User agency wins: if you want Snap or Flatpak later, `sudo apt install snapd` works normally. |
| **Ready-to-play codecs** | Ships Mint-style multimedia readiness out of the box (`kubuntu-restricted-extras`, `gstreamer1.0-libav`, `gstreamer1.0-plugins-ugly`, `gstreamer1.0-plugins-bad`). |
| **Narrow, respectful swaps** | Only named flagship apps are swapped; core Kubuntu/Plasma utilities (**Dolphin**, Konsole, Kate, Okular, Spectacle, Gwenview, and APT-only **Discover**) stay intact. |

### Why AppGrid + Discover + GDebi?

- **AppGrid** (`dark1ltg/AppGrid`) is the primary software center — fast, clean, category-organized browsing and one-click installation over native APT/AppStream catalogs.
- **Discover** remains installed (stripped of its Snap backend) for users who want Plasma add-ons or KDE's native updater.
- **GDebi** is the default double-click handler for downloaded `.deb` files so installing standalone Debian packages is instant and transparent.

---

## 5. Curated Default Applications

| Role | Noxis Default | Replaced on Base | Why This Choice |
|------|---------------|------------------|-----------------|
| **Web Browser** | **Vivaldi** | Firefox | Power-user tab management, sidebar ergonomics that mirror Noxis's own left/right rail philosophy, delivered via Vivaldi's official APT repository. |
| **Software Center** | **AppGrid** | *(Discover kept secondary, APT-only)* | Fast, modern, APT-native storefront that makes browsing `.deb` software effortless without Snap clutter. |
| **Music Player** | **Meridian** | Elisa | Built in the same night-sky design family as Noxis — offers an offline constellation and mood-map music library view. |
| **Video Editor** | **Cinelerra-GG 5.1 Infinity** | Kdenlive | Studio-grade non-linear editor packaged as a native `.deb` in its stable classic 4-window workspace (`Viewer`, `Compositor`, `Program`, `Resources`), cleanly unified under a single left-panel tile via `StartupWMClass=Cinelerra`. |
| **Video Player** | **VLC** | Haruna / Dragon | Universal codec compatibility paired with preinstalled restricted extras and GStreamer plugins. |
| **Office Suite** | **Calligra** | LibreOffice | Lightweight, Qt/KDE-native office suite aligned with Plasma's visual and toolkit consistency. |
| **Personal Finance** | **HomeBank** | *(Added)* | Clean, offline-first personal budgeting and expense tracking out of the box. |
| **Local `.deb` Installer** | **GDebi** | *(Added)* | Fast, dependency-resolving GUI installer for local `.deb` packages. |
| **File Manager & Utilities** | **Dolphin**, Konsole, Kate, Okular, Spectacle, Gwenview | *(Kept)* | Best-in-class native KDE utilities left untouched. |

### Spotlight: Multi-Window Cinelerra-GG Unified on the Panel

Professional editors often prefer Cinelerra-GG's classic **four-window layout** (`Viewer`, `Compositor`, `Program`, `Resources`) so each monitor or workspace quadrant can be arranged freely. Historically, multi-window X11/Wayland apps scatter four separate entries across the taskbar. Noxis packages stable **Cinelerra-GG 5.1 Infinity** (`cinelerra-gg_5.1.20261031-1_amd64.deb`) with `StartupWMClass=Cinelerra`, so KWin maps all four windows to `desktopFileName="cinelerra"` and Plasma groups them cleanly under **one** Cinelerra-GG tile on the left panel.

![Cinelerra-GG 5.1 Infinity 4-window workspace grouped into one left-panel tile](screenshots/05-cinelerra-multiwindow.png)

### Spotlight: Meridian Music Player

**Meridian** (`dark1ltg/Meridian`) turns local music libraries into an interactive dark constellation and mood map, matching Noxis's Breeze Dark + cyan/indigo night-sky palette out of the box.

![Meridian music player on Noxis](screenshots/06-meridian-music.png)

---

## 6. End-to-End Boot & Installer Experience

Rather than leaving upstream Kubuntu screens visible until the desktop loads, Noxis delivers a cohesive identity across every boot and installation stage:

- **GRUB & Plymouth:** Custom Noxis GRUB branding plus a 32-frame animated glow Plymouth graphical theme (`noxis-logo`) and matching text fallback (`noxis-text`) baked into the live `initrd`.
- **Live Welcome Prompt (`noxis-installer-prompt`):** A custom PyQt6 welcome experience letting users immediately choose **Try Noxis** or **Install Noxis**, switch system language, or configure Wi-Fi before entering the desktop or installer.
- **Branded Calamares Installer:** Dark Noxis sidebar theme, logo, and a **7-slide 1920×1080 feature tour** highlighting the Noxis Side Shell, AppGrid, curated app defaults, left-panel ergonomics, and APT-first freedom.
- **SDDM & KSplash:** Matching night-sky login and splash screens transitioning seamlessly into the Plasma 6 session.

![Welcome to Noxis live boot screen](screenshots/01-welcome-prompt.png)

![Branded Noxis Calamares installer](screenshots/02-calamares-installer.png)

---

## 7. Explicit Non-Goals

To stay maintainable across the entire 26.04 LTS lifecycle, Noxis intentionally avoids:

- **Forking KWin or Plasma** — all customization stays within standard Plasma 6 Look-and-Feel, QML plasmoids, KWin scripts, and Debian packaging.
- **Duplicating every System Settings module** — the Side Shell focuses on daily controls and hands off cleanly to `systemsettings`.
- **Shipping base defaults as Snaps, Flatpaks, or raw AppImages** — everything seeded on the ISO is a proper `.deb` package.
- **APT-blocking alternative ecosystems** — users retain full freedom to install `snapd` or `flatpak` afterward.
- **Replacing Dolphin** — Plasma's flagship file manager stays default.

---

## 8. Ongoing Critique & Design Trade-offs

Feedback is always welcome (see [FEEDBACK.md](./FEEDBACK.md)) on Noxis's most opinionated choices:

1. **Calligra vs. LibreOffice:** Calligra keeps the image lean and Qt-native, while LibreOffice remains the mainstream DOCX/XLSX benchmark.
2. **Cinelerra-GG 5.1 Infinity as default editor:** Extremely capable and authentically multi-window, though with a steeper learning curve than casual editors.
3. **Bottom-right hot corner sensitivity:** Fast for one-flick Side Shell access on single displays, worth continued testing on multi-monitor edges.
4. **Third-party repository packaging:** Maintaining clean automated rebuilds for Vivaldi, AppGrid, Meridian, and Cinelerra-GG across 26.04 point releases.
