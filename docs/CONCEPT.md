# Noxis — Product Write-up & Design Architecture

**Release baseline:** **Noxis 26.04.1 LTS** (packaging `0.2.26`, built on Kubuntu 26.04.1 LTS "Resolute Raccoon" / KDE Plasma 6 Wayland).  
**Product family:** Night-sky aesthetic shared with **Meridian**, Noxis's bundled music player.

---

## 1. The Idea Behind Noxis

**KDE Plasma's power, without the clutter. Ubuntu LTS's stability, without the Snap baggage.**

**Noxis** is an opinionated, **APT-first Linux desktop** built on **Kubuntu 26.04 LTS** and **KDE Plasma 6**. Most Linux distros force an awkward compromise: either you accept a busy, old-school desktop that takes an hour of tweaking before it feels right, or you switch to a heavily forked desktop environment that breaks when upstream moves on.

Noxis takes a simpler, smarter route. Under the hood, it stays 100% true to Ubuntu LTS and upstream KDE Plasma — stock KWin Wayland, PipeWire, NetworkManager, PowerProfiles, standard APT repositories, and full System Settings when you need them. On top of that foundation, Noxis reshapes the everyday experience into a calm, cohesive **night-sky desktop** that feels finished the moment it boots:

> **Design rule: Plasma-first restraint.** Never fork what KDE already does well. Put the craft into a cleaner spatial layout, a fast right-edge Control Center for everyday adjustments, thoughtful native `.deb` defaults, and cohesive branding from boot to desktop.

### Five Things That Set Noxis Apart

1. **A calmer, screen-friendly layout** — A slim 56px left dock gives you back vertical space on laptops and widescreens, while left-aligned **Minimize & Close** buttons remove visual clutter (with double-click titlebar to maximize still one effortless gesture away).
2. **Everyday controls in one smooth slide (`org.noxis.sideshell`)** — Flick the bottom-right corner or press `Meta+A`, and a Deepin-inspired right-edge Control Center glides in with your clock, volume, brightness, Wi-Fi, Bluetooth, Night Light, Do Not Disturb, power modes, and notifications — plus one clean button to open full KDE System Settings whenever you want to go deeper.
3. **Fast native `.deb` apps — zero Snap baggage, zero artificial lock-in** — `snapd`, Snap Store, Discover's Snap backend, Flatpak, and AppImage helpers are absent from the base ISO, and media codecs are ready to play out of the box. Unlike distros that hard-block Snaps with APT pins, Noxis leaves you in charge: install them later anytime if you want.
4. **Curated apps with real character** — Vivaldi, AppGrid, Meridian, classic 4-window Cinelerra-GG 5.1 Infinity (unified cleanly under one dock tile), Calligra, VLC, HomeBank, and GDebi — while keeping Dolphin and KDE's best core utilities untouched.
5. **Polished from power button to desktop** — One consistent dark night-sky identity across GRUB, a 32-frame animated Plymouth boot splash, SDDM, the live Welcome prompt, the branded Calamares installer & 7-slide tour, KSplash, and Breeze Dark + Ubuntu typography.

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
- A minimal tray (clipboard and notifications only), and the **Side Shell** toggle button, with volume, network, Bluetooth, battery, brightness, and the clock all living in the Side Shell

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
| **Good (complete in-rail)** | Dedicated rail pages | **Sound** (volume, mic, devices), **Network** (PlasmaNM scan/select/connect; VPN & full editor via Advanced), **Bluetooth**, **Power** (battery readout & power profiles), **Appearance** (installed Breeze themes & wallpapers), **Display** (brightness & quick display settings), **About** |
| **Limited (essentials + handoff)** | Focused rail page + KCM button | **Keyboard** & quick layout/input actions with direct handoff to the relevant KCM |
| **Handoff (full Plasma power)** | Single **Advanced Settings** button | User accounts, firewall/security, accessibility, SDDM login, startup services, "Get New Themes/Wallpapers", and deep KWin tuning — opens stock **Plasma System Settings** directly |

**Plasma always stays authoritative.** Any toggle made in the Side Shell writes to the real Plasma/KWin/PipeWire/NetworkManager/UPower backend immediately.

### Side Shell backends

Optional Plasma modules load behind QML `Loader`s so a missing plugin cannot take down Home or a whole page.

| Control | Backend |
|---------|---------|
| **Sound** (volume, mute, mic) | `org.kde.plasma.private.volume` from plasma-pa. Mic controls use a real capture source and skip sink monitors and the dummy `auto_null` source. |
| **Brightness** | PowerDevil brightness plugin |
| **Network / Wi-Fi** | PlasmaNM |
| **Bluetooth** | BlueDevil / BluezQt. Home and the Bluetooth page power the adapter through `BluezQt.Manager`. The device list shows paired devices, including blocked ones with Unblock. |
| **Power** | PowerDevil battery model and power-profile control. The summary uses a present system battery, empty-bay, desktop, and UPS states. Peripheral mouse/keyboard batteries stay off the laptop summary. |
| **Do Not Disturb** | NotificationManager settings, including Plasma automatic DND for fullscreen and mirrored screens, plus notification-sound mute while DND is active. |
| **Night Light** | `noxis-cc-helpers night-light` / `night-light-status` writing KWin `NightColor` (`Active` + `Mode=Constant` while enabled). |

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
