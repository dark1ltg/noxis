# Noxis 26.04.1 LTS

**A calm, focused, APT-first Linux desktop built on Kubuntu 26.04 LTS and KDE Plasma 6 — pairing KDE's stability with a Deepin-inspired slide-over Control Center, disciplined left-rail ergonomics, zero Snap on the base image, and a curated native `.deb` application suite.**

![Noxis 26.04.1 LTS desktop with 56px left panel, left-only window controls, and the live Noxis Side Shell](docs/screenshots/03-desktop-sideshell.png)

---

## Why Noxis?

Stock KDE Plasma is extraordinarily capable, but out of the box it defaults to a traditional bottom taskbar, right-aligned window buttons, deeply nested System Settings pages, and — on Ubuntu-based spins — a Snap-seeded software stack.

**Noxis** keeps everything that makes Kubuntu LTS and Plasma 6 rock-solid (stock KWin Wayland, PipeWire, NetworkManager, PowerProfiles, standard APT repositories, and full KDE power underneath), while rethinking the daily interaction layer into a single coherent **night-sky desktop**:

- **Zero-clutter spatial layout:** A compact **56px left panel** keeps your launcher, running apps, clock, and tray anchored on the left edge, freeing vertical screen space on modern widescreen displays.
- **Right-edge Noxis Side Shell (`org.noxis.sideshell`):** A Deepin-inspired slide-over Control Center with a Raven-style Home view (clock, audio & brightness sliders, Do Not Disturb, Night Light, Bluetooth, notifications) and focused quick-settings pages (`Display`, `Sound`, `Network`, `Bluetooth`, `Power`, `Appearance`, `Keyboard`, `About`). Everything advanced hands off cleanly to full Plasma System Settings via one button — no parallel settings daemon, no dead categories. Open it anytime with **`Meta+A`**, the **bottom-right hot corner**, or the **panel button**.
- **Minimalist window chrome:** Titlebars keep only **Minimize** and **Close** on the **left** edge. There is no maximize button cluttering the decoration — **double-click any titlebar** to maximize or restore.
- **APT-first, zero Snap on base — without blocking:** `snapd`, Snap Store, Discover's Snap backend, Flatpak, and AppImage helpers are completely absent from the base image. Unlike Linux Mint, Noxis **never APT-pins or forbids** them: if you want `snapd` or `flatpak` later, a standard `sudo apt install` works without fighting your OS.
- **Curated native `.deb` defaults:** Every headline app — including **Vivaldi**, **AppGrid**, **Meridian**, **Cinelerra-GG 5.1 Infinity**, **Calligra**, **VLC** (with restricted codecs), **HomeBank**, and **GDebi** — ships as a real `.deb` package ready out of the box.
- **Cohesive end-to-end identity:** Custom Noxis branding runs seamlessly from GRUB and a 32-frame animated Plymouth boot splash through SDDM, the live `Welcome to Noxis` prompt, a branded Calamares installer with a 7-slide feature tour, KSplash, and Breeze Dark + Ubuntu typography.

---

## What Makes Noxis Unique — Visual Tour

All screenshots below were captured directly from a live 1440×900 session booted from `noxis-26.04.1-amd64.iso`.

### 1. APT-First Software with AppGrid & Zero Snap Stack

**AppGrid** (`dark1ltg/AppGrid`) is Noxis's primary software center — a fast, visual, category-driven storefront backed directly by native APT/AppStream packages. **Discover** remains installed (with its Snap backend removed) for KDE add-ons, and **GDebi** handles local `.deb` files on double-click. As shown in Konsole, `snapd` is completely absent from the base system while every default app is a native binary under `/usr/bin`.

![AppGrid software center and Konsole verifying zero Snap and native packages](docs/screenshots/04-appgrid-and-chrome.png)

### 2. Classic 4-Window Cinelerra-GG 5.1 Infinity — Grouped Into One Panel Tile

Noxis ships stable **Cinelerra-GG 5.1 Infinity** packaged as a native Ubuntu 26.04 `.deb` (`cinelerra-gg`) in its authentic **4-window studio workspace** (`Viewer`, `Compositor`, `Program`, and `Resources`) — rather than forcing an experimental alpha or shipping an unintegrated AppImage. Its desktop entry sets `StartupWMClass=Cinelerra`, so KWin and Plasma cleanly bind all four independent windows under **a single Cinelerra-GG tile** on the left panel.

![Cinelerra-GG 5.1 Infinity 4-window layout grouped into one left-panel tile](docs/screenshots/05-cinelerra-multiwindow.png)

### 3. Meridian — Night-Sky Offline Music Player

Designed in the same night-sky visual family as Noxis, **Meridian** (`dark1ltg/Meridian`) ships out of the box as the default music player — bringing an interactive constellation and mood-map library view to your local audio collection.

![Meridian music player running on Noxis](docs/screenshots/06-meridian-music.png)

### 4. First-Boot Welcome & Branded Calamares Installer

Booting the live ISO greets you with a custom PyQt6 **Welcome to Noxis 26.04.1 LTS** prompt (`Try Noxis` or `Install Noxis` plus language and Wi-Fi setup) and launches directly into a dark-themed **Noxis Calamares Installer** featuring a 7-slide visual tour of the distro.

![Welcome to Noxis live boot prompt](docs/screenshots/01-welcome-prompt.png)

![Branded Noxis Calamares installer](docs/screenshots/02-calamares-installer.png)

---

## System & Application Overview

| Area | Noxis 26.04.1 LTS Default | Notes |
|------|---------------------------|-------|
| **Base OS** | Kubuntu 26.04.1 LTS (Resolute Raccoon) | KDE Plasma 6 (Wayland), Ubuntu 26.04 APT repos |
| **Visual Identity** | Breeze Dark + Ubuntu / Ubuntu Mono | Custom GRUB, animated Plymouth, SDDM, KSplash, wallpaper |
| **Primary Panel** | 56px left-edge vertical panel | Kickoff launcher, grouped icon tasks, tray, clock, Side Shell button |
| **Window Controls** | Left-aligned **Minimize** & **Close** only | Double-click titlebar to maximize/restore |
| **Side Shell** | `org.noxis.sideshell` (right-edge dock) | Raven-style Home + live Plasma settings; **Advanced** → System Settings |
| **Hot Corner & Key** | Bottom-right hot corner (`noxis-hotcorner`) & `Meta+A` | Preserves Plasma's top-left Overview hot corner |
| **Web Browser** | **Vivaldi** | Official APT repo; Firefox removed from base |
| **Software Store** | **AppGrid** (primary) + **Discover** (APT-only) | Local `.deb` files open in **GDebi** |
| **Office Suite** | **Calligra** | Plasma-native suite; LibreOffice removed from base |
| **Music Player** | **Meridian** | Native `.deb`; Elisa removed from base |
| **Video Player** | **VLC** + restricted codecs | `kubuntu-restricted-extras` + GStreamer `libav`/`ugly`/`bad`; Haruna removed |
| **Video Editor** | **Cinelerra-GG 5.1 Infinity** | Native `.deb`; classic 4-window UI grouped under 1 panel tile; Kdenlive removed |
| **Personal Finance** | **HomeBank** | Native `.deb` |
| **File Manager & Core** | **Dolphin**, Konsole, Kate, Okular, Spectacle, Gwenview | Standard Plasma apps preserved |
| **Snap / Flatpak / AppImage** | Absent from base image | **Not APT-blocked** — install anytime if desired |

---

## Building & Remastering

<details>
<summary><strong>Expand build &amp; ISO remastering guide</strong> (<code>.deb</code> packages, vendor apps, and full bootable ISO)</summary>

### 1. Build the Noxis system packages (`.deb`)

```bash
chmod +x scripts/*.sh iso/hooks/*.sh iso/scripts/*.sh
make package          # → dist/*.deb
```

Install directly on an existing Kubuntu 26.04 / Plasma 6 system:

```bash
sudo apt install ./dist/plasma-noxis-sideshell_*.deb \
  ./dist/noxis-look-and-feel_*.deb \
  ./dist/noxis-default-apps_*.deb \
  ./dist/noxis-desktop_*.deb
```

### 2. Build vendor packages (`AppGrid`, `Meridian`, `Cinelerra-GG 5.1`)

```bash
./scripts/build-vendor-debs.sh    # → dist/vendor/*.deb
```

To compile Cinelerra-GG directly from git sources instead of repackaging the verified upstream release payload:

```bash
./scripts/build-cinelerra-deb.sh
```

### 3. Build the full Noxis ISO

One-command local build (downloads & verifies Kubuntu 26.04.1 LTS, builds all Noxis + vendor `.deb`s, and remasters the bootable hybrid ISO; requires `sudo` and ~25 GB free disk space):

```bash
./scripts/build-iso-local.sh      # → ./iso-build/noxis-26.04.1-amd64.iso
```

Or remaster against a local Kubuntu ISO you already have:

```bash
make package
./scripts/build-vendor-debs.sh
sudo ./iso/scripts/remaster.sh /path/to/kubuntu-26.04.1-desktop-amd64.iso /path/to/workdir
# → workdir/noxis-26.04.1-amd64.iso
```

Cubic + hooks under `iso/hooks/` are also supported; see **[iso/README.md](iso/README.md)** for full remastering details.

</details>

---

## Repository Layout

```text
plasmoids/          org.noxis.sideshell — Plasma 6 QML right-edge Control Center & Raven Home
look-and-feel/      org.noxis.desktop — Plasma global theme, left-panel layout, KSplash
kwin/               Titlebar rules (left Min/Close, dblclick maximize) + bottom-right hot corner
defaults/           MIME defaults, APT seed/purge lists, Plymouth, SDDM, Calamares branding & slides
packaging/          Debian control, changelog, conffiles, and postinst metadata
scripts/            .deb builders (Noxis core, vendor apps, Cinelerra-GG, local ISO builder)
iso/                Live ISO remaster script, chroot hooks, and documentation
docs/               Product write-up (CONCEPT.md), roadmap, feedback, and live screenshots
```

## Documentation

- **[docs/CONCEPT.md](docs/CONCEPT.md)** — Full product description, design philosophy, and architectural rationale
- **[docs/ROADMAP.md](docs/ROADMAP.md)** — Shipped milestones and locked product decisions
- **[docs/FEEDBACK.md](docs/FEEDBACK.md)** — Critique & review notes
- **[iso/README.md](iso/README.md)** — ISO remastering and Cubic hook guide

## License

TBD.
