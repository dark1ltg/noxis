# Noxis 26.04.1 LTS

### KDE Plasma's power, without the clutter. Ubuntu LTS's stability, without the Snap baggage.

**Noxis** is a sleek, dark-by-default Linux desktop built on **Kubuntu 26.04 LTS** and **KDE Plasma 6** — designed to feel calm, cohesive, and genuinely ready to use from the very first boot.

Instead of handing you a traditional bottom taskbar, a maze of settings windows, and a Snap-heavy software stack, Noxis pairs rock-solid Ubuntu LTS foundations with a clean left-edge workspace, a fast slide-over Control Center on the right, native `.deb` apps with real personality, and a consistent night-sky look from the moment your PC turns on.

![Noxis 26.04.1 LTS desktop with 56px left panel, left-only window controls, and the live Noxis Side Shell](docs/screenshots/03-desktop-sideshell.png)

---

## What Makes Noxis Different?

Most Linux distros ask you to pick a side: polished and opinionated *or* flexible and rock-solid; clean and Snap-free *or* free of heavy-handed package bans. **Noxis refuses that trade-off.**

- **A desktop built for modern screens and focus.** A slim **56px left-edge dock** gives you back vertical space on laptops and widescreens. Window titlebars keep just **Minimize and Close** on the left — no extra chrome cluttering your view, and a quick **double-click on any titlebar** maximizes or restores your window.
- **Everyday controls in one smooth slide.** Flick your cursor to the bottom-right corner or tap **`Meta+A`**, and the **Noxis Side Shell** glides out from the right edge with everything you actually adjust every day: volume, brightness, Wi-Fi, Bluetooth, Night Light, Do Not Disturb, power modes, themes, and notifications. Sound, brightness, Wi-Fi, Bluetooth, power, and Do Not Disturb talk to the same Plasma backends as the stock tray. Night Light stays on the Side Shell KWin helper. No hunting through ten settings tabs just to switch headphones — and when you *do* want deep KDE customization, full Plasma System Settings is always one click away.
- **Native speed, zero Snap clutter, zero lock-in.** Every app that ships on Noxis is a fast, native `.deb` package, with media codecs preinstalled and ready to play. There is no `snapd` running in the background and no Snap listings cluttering your app store. Yet unlike distros that hard-block Snaps or Flatpaks, Noxis trusts you: if you ever want them later, a standard `sudo apt install` works without a fight.
- **Hand-picked apps with actual personality.** Noxis skips the generic default bundle and ships a thoughtful daily toolkit out of the box — **Vivaldi** for power-user browsing, **AppGrid** for clean visual app discovery, **Meridian** for exploring your music library like a night sky, **Cinelerra-GG 5.1** for serious video editing, **Calligra**, **VLC**, **HomeBank**, and **Dolphin**.
- **Finished from power button to desktop.** No abrupt jumps between mismatched boot screens and generic installers. Noxis carries one cohesive night-sky identity from the glowing boot animation and live Welcome screen through the dark Calamares installer, login screen, and desktop.
- **Real KDE Plasma underneath — never a fragile fork.** Noxis doesn't reinvent KWin, PipeWire, NetworkManager, or Plasma's settings engine. Everything custom is a clean, lightweight layer over upstream Kubuntu LTS, so your updates stay boring and reliable.

### Who Noxis Is Built For

- People who love **KDE Plasma's speed and power**, but want a calmer, more modern Deepin/macOS-inspired daily flow right out of the box.
- **Ubuntu & Kubuntu users** who want a clean, fast **APT-first system without Snaps**, without being lectured or locked out of installing other formats later.
- **Creators and everyday power users** who want codecs, a great browser, a visual software center, and real creative tools ready on first boot — not after an hour of post-install chores.

---

## See What Sets It Apart

Every screenshot below was captured directly from a live 1440×900 session booted from `noxis-26.04.1-amd64.iso`.

### Fast, Visual Native Software — With Zero Snap Baggage

**AppGrid** puts native Ubuntu software front and center in a clean, browseable grid — no Snap packages sneaking into your search results and no background `snapd` daemon. **Discover** stays on board (APT-only) for KDE add-ons, and **GDebi** installs local `.deb` files on a double-click.

![AppGrid software center and Konsole verifying zero Snap and native packages](docs/screenshots/04-appgrid-and-chrome.png)

### Serious Multi-Window Video Editing, Tamed for a Clean Dock

Most distros either skip a pro editor or hand you a stripped-down default. Noxis ships stable **Cinelerra-GG 5.1 Infinity** as a native `.deb` in its authentic **4-window studio layout** (`Viewer`, `Compositor`, `Program`, and `Resources`) — and wires it cleanly into Plasma so all four windows stay grouped under **one single Cinelerra-GG icon** on the left panel instead of sprawling across your dock.

![Cinelerra-GG 5.1 Infinity 4-window layout grouped into one left-panel tile](docs/screenshots/05-cinelerra-multiwindow.png)

### Meridian — A Music Player Made for the Same Night Sky

Bundled right out of the box, **Meridian** turns your local offline music library into an interactive constellation and mood map — sharing the same dark, focused visual language as the rest of Noxis.

![Meridian music player running on Noxis](docs/screenshots/06-meridian-music.png)

### Polished From the Very First Screen

Boot the live USB and you're greeted by a clean **Welcome to Noxis** prompt where you can jump straight into **Try Noxis** or **Install Noxis**, pick your language, or join Wi-Fi — leading directly into a custom dark **Noxis Installer** with a 7-slide tour of the desktop.

![Welcome to Noxis live boot prompt](docs/screenshots/01-welcome-prompt.png)

![Branded Noxis Calamares installer](docs/screenshots/02-calamares-installer.png)

---

## At a Glance

| Area | Noxis 26.04.1 LTS Default | Why It's There |
|------|---------------------------|----------------|
| **Foundation** | Kubuntu 26.04.1 LTS (Resolute Raccoon) | Long-term Ubuntu stability + modern KDE Plasma 6 (Wayland) |
| **Look & Feel** | Breeze Dark + Ubuntu / Ubuntu Mono | Custom GRUB, animated Plymouth splash, SDDM, KSplash, and wallpaper |
| **Workspace Panel** | 56px left-edge vertical dock | Maximizes vertical screen space with grouped app icons, clipboard and notifications, and the Side Shell toggle |
| **Window Controls** | Left-aligned **Minimize** & **Close** only | Less clutter; double-click any titlebar to maximize/restore |
| **Control Center** | **Noxis Side Shell** (`org.noxis.sideshell`, packaging `0.2.26`) | Right-edge slide-over for daily toggles + one-click **Advanced Settings**. Plasma QML backends for Sound, Brightness, Network, Bluetooth, Power, and DND; Night Light via `noxis-cc-helpers` |
| **Quick Access** | Bottom-right hot corner & **`Meta+A`** | Instant Side Shell without giving up Plasma's top-left Overview corner |
| **Web Browser** | **Vivaldi** | Power-user tab & sidebar workflow via official APT repo (Firefox removed) |
| **Software Store** | **AppGrid** + **Discover** (APT-only) | Fast visual `.deb` storefront; **GDebi** handles local `.deb` downloads |
| **Office Suite** | **Calligra** | Lightweight, Qt/KDE-native suite (LibreOffice removed from base) |
| **Music Player** | **Meridian** | Offline constellation & mood-map music player built for Noxis |
| **Video Player** | **VLC** + media codecs | Plays virtually anything immediately (`kubuntu-restricted-extras` + GStreamer) |
| **Video Editor** | **Cinelerra-GG 5.1 Infinity** | Native `.deb`; classic 4-window workspace grouped into 1 panel tile |
| **Personal Finance** | **HomeBank** | Clean, private, offline budgeting right out of the box |
| **Core KDE Apps** | **Dolphin**, Konsole, Kate, Okular, Spectacle, Gwenview | Keeps Plasma's best everyday tools untouched |
| **Snap / Flatpak / AppImage** | Not preinstalled — **never blocked** | Clean APT base by default; install any format later with zero roadblocks. Flatpak in one click: turn it on in AppGrid Settings and AppGrid installs Flatpak and adds Flathub (password prompt once) |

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
                    Sound/Brightness/Network/Bluetooth/Power/DND use Plasma applet backends;
                    Night Light uses defaults/bin/noxis-cc-helpers.sh
look-and-feel/      org.noxis.desktop — Plasma global theme, left-panel layout, KSplash
kwin/               Titlebar rules (left Min/Close, dblclick maximize) + bottom-right hot corner
defaults/           MIME defaults, APT seed/purge lists, Plymouth, SDDM, Calamares branding & slides
packaging/          Debian control, changelog, conffiles, and postinst metadata
scripts/            .deb builders (Noxis core, vendor apps, Cinelerra-GG, local ISO builder)
iso/                Live ISO remaster script, chroot hooks, and documentation
docs/               Product write-up (CONCEPT.md), roadmap, feedback, and live screenshots
```

## Documentation

- **[docs/CONCEPT.md](docs/CONCEPT.md)** — Full product story, design philosophy, and architecture
- **[docs/ROADMAP.md](docs/ROADMAP.md)** — Shipped milestones and locked product decisions
- **[docs/FEEDBACK.md](docs/FEEDBACK.md)** — Critique & review notes
- **[iso/README.md](iso/README.md)** — ISO remastering and Cubic hook guide

## License

Noxis-authored code, configuration, and artwork is licensed under the [BSD 2-Clause License](LICENSE).

This covers the build and remaster scripts, `.deb` packaging, the Side Shell plasmoid and KWin scripts, the look-and-feel package, Noxis defaults and configuration, and the generated Noxis branding.

Not covered: Kubuntu and KDE packages, the vendored apps (AppGrid, Meridian, Cinelerra-GG), and third-party assets such as the Plymouth icon set. Those keep their upstream licenses. The Ubuntu and Kubuntu names and logos are Canonical trademarks, and the Noxis name and logo are not granted under this license either. The full list of excluded files is in [packaging/debian/copyright](packaging/debian/copyright).
