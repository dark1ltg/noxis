# Noxis Roadmap & Milestone Status

This document tracks the locked product decisions and build milestones derived from [CONCEPT.md](./CONCEPT.md).

**Current release baseline:** **Noxis 26.04.1 LTS** (packaging `0.2.26`) — bootable, live-verified hybrid ISO (`noxis-26.04.1-amd64.iso`).

---

## Locked Product Decisions

1. **Name & Theme:** **Noxis** (night-sky identity aligned with **Meridian**).
2. **Base:** **Kubuntu 26.04.1 LTS** ("Resolute Raccoon", KDE Plasma 6 / Qt 6 Wayland).
3. **Plasma-first architecture:** Use stock Plasma/KWin/PipeWire/NetworkManager/PowerProfiles; keep custom code confined to a thin veneer and distro policy.
4. **Side Shell hierarchy:**
   - Rail exposes only **Good** and **Limited** controls that the plasmoid genuinely backs.
   - Single **Advanced Settings** button hands off to full Plasma System Settings.
   - Zero empty or stubbed categories.
5. **Desktop chrome:** 56px left panel; Breeze Dark; Ubuntu / Ubuntu Mono fonts; left-aligned Minimize & Close only; double-click titlebar to maximize; bottom-right hot corner (`noxis-hotcorner`) + `Meta+A`.
6. **Curated native `.deb` defaults:** Vivaldi, AppGrid, Meridian, Cinelerra-GG 5.1 Infinity (classic 4-window UI grouped under one panel tile), Calligra, VLC + restricted codecs, HomeBank, GDebi; core KDE utilities preserved (Dolphin, Konsole, Kate, Okular, Spectacle, Gwenview, Discover without Snap backend).
7. **Packaging policy:** Zero `snapd`, Snap Store, Discover Snap backend, Flatpak, or AppImage helpers on the base ISO — with **zero Mint-style APT blocking** if users choose to install them later.

---

## Completed Build Phases (`v0.1.0` → `v0.2.26`)

- [x] **Phase 1 — `plasma-noxis-sideshell` (`org.noxis.sideshell`):** Full-height right-edge `PlasmaCore.Dialog.Dock`, Raven-style Home (clock, audio/brightness sliders, DND, Night Light, Bluetooth, notifications), Good/Limited pages (`Display`, `Sound`, `Network`, `Bluetooth`, `Power`, `Appearance`, `Keyboard`, `About`), single Advanced Settings handoff, D-Bus service (`org.noxis.SideShell`), and zero-polling toggle.
- [x] **Phase 2 — `noxis-look-and-feel` & KWin ergonomics:** 56px left panel layout, Breeze Dark + Ubuntu fonts, left-only Minimize/Close chrome + double-click maximize, `KWin.ElectricBottomRight` hot corner preserving top-left Overview, `Meta+A` shortcut, SDDM, and KSplash.
- [x] **Phase 3 — `noxis-default-apps` & APT-first Snap purge:** Seed/purge lists, MIME defaults (Vivaldi web, VLC media, Okular PDF, GDebi `.deb`), Vivaldi official APT repository, and clean Snap/Flatpak/AppImage omission without blocking.
- [x] **Phase 4 — Vendor `.deb` pipeline & `noxis-desktop` metapackage:** `scripts/build-vendor-debs.sh` packaging **AppGrid** (`1.0.0`), **Meridian** (`1.3.6`), and classic 4-window **Cinelerra-GG 5.1 Infinity** (`5.1.20261031-1`, with `StartupWMClass=Cinelerra` panel grouping).
- [x] **Phase 5 — End-to-end rebranding & ISO remastering:** Custom GRUB, 32-frame animated Plymouth theme (`noxis-logo` + `noxis-text`) rebuilt into `casper/initrd`, PyQt6 `Welcome to Noxis` live prompt, branded Calamares installer + 7 custom feature slides, `iso/scripts/remaster.sh`, `scripts/build-iso-local.sh`, and live QEMU+KVM verification.
- [x] **Phase 6 — Side Shell Plasma backends (`0.2.24`–`0.2.26`):** Sound, Bluetooth, Power, and Do Not Disturb moved onto plasma-pa, BlueDevil/BluezQt, PowerDevil battery/profiles, and NotificationManager QML backends. Night Light remains on the kwinrc helper. `0.2.25` fixed system-battery vs peripheral/UPS/desktop reporting, capture-source mic selection, Plasma DND including notification sounds, Bluetooth power settle and paired-device listing, and related loader/layout issues. `0.2.26` updates README, CONCEPT, ROADMAP, packaging descriptions, helper comments, and plasmoid metadata to match that architecture.

---

## Next Priorities

- **Bare-metal & multi-monitor QA:** Verify Calamares full-disk installation, Nvidia/AMD/Intel GPU boot paths, and bottom-right hot corner ergonomics across multi-display layouts.
- **Automated package & ISO release pipeline:** CI workflow for building core + vendor `.deb` packages and reproducible ISO checksums on point releases (`26.04.x`).
- **Community feedback fold-in:** Incorporate real-world usability feedback recorded in [FEEDBACK.md](./FEEDBACK.md).
