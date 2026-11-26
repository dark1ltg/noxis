# Noxis

**Noxis** is a **Kubuntu 26.04 LTS** remix: APT-first Plasma desktop with a Deepin-styled side shell, curated defaults, and **no Snap stack** on the base image (without Mint-style blocking).

> **Private repo:** https://github.com/dark1ltg/noxis

## What you get

| Area | Choice |
|------|--------|
| Base | Kubuntu 26.04 LTS (Resolute), Plasma 6 |
| Theme | Breeze Dark + Ubuntu / Ubuntu Mono fonts |
| Panel | Left start panel with Noxis side shell |
| Windows | Left min/close only; double-click titlebar maximizes |
| Side shell | Plasma QML plasmoid; Good/Limited in-rail; one **Advanced** → System Settings |
| Hot corner | Bottom-right toggles the side shell (`noxis-hotcorner`) |
| Browser | Vivaldi (Firefox purged) |
| Office | Calligra (LibreOffice purged) |
| Music / video | Meridian / VLC |
| Video editor | Cinelerra GG Infinity (`.deb` from source) |
| Store | AppGrid preferred; Discover stays (no Snap backend) |
| Other | Homebank, GDebi, Mint-style codecs, Dolphin |
| Snap/Flatpak/AppImage | Not on base; not blocked |

## Build packages (this repo)

```bash
chmod +x scripts/*.sh iso/hooks/*.sh iso/scripts/*.sh
make package          # → dist/*.deb
```

Install on a Plasma 6 / Kubuntu system:

```bash
sudo apt install ./dist/plasma-noxis-sideshell_*.deb \
  ./dist/noxis-look-and-feel_*.deb \
  ./dist/noxis-default-apps_*.deb \
  ./dist/noxis-desktop_*.deb
```

Cinelerra GG (on a 26.04 build host with sources cloned):

```bash
./scripts/build-cinelerra-deb.sh
```

## Remaster the ISO

1. Build `.deb`s with `make package`.
2. Follow **[iso/README.md](iso/README.md)** (Cubic recommended).
3. Or run the stub checklist:
   ```bash
   ./iso/scripts/remaster-stub.sh /path/to/kubuntu-26.04-desktop-amd64.iso
   ```

Hooks under `iso/hooks/` purge Snap/replaced apps, add Vivaldi, seed defaults, and apply look-and-feel.

## Repo layout

```
plasmoids/          org.noxis.sideshell (Control Center side shell)
look-and-feel/      org.noxis.desktop
kwin/               Titlebar + hot-corner helper
defaults/           MIME, seed/purge lists, vendor notes
packaging/          Debian control metadata
scripts/            .deb builders
iso/                Remaster hooks + docs
docs/               CONCEPT, FEEDBACK, ROADMAP
```

## Docs

- [docs/CONCEPT.md](docs/CONCEPT.md) — product write-up  
- [docs/FEEDBACK.md](docs/FEEDBACK.md) — feedback intake  
- [docs/ROADMAP.md](docs/ROADMAP.md) — build phases  

## License

TBD.
