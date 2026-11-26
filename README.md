# Noxis

**Noxis** is a planned **Kubuntu 26.04 LTS** remix: APT-first Plasma desktop with a Deepin-styled side shell, curated defaults, and **no Snap stack** on the base image (without Mint-style blocking).

> **Private repo:** https://github.com/dark1ltg/noxis

## Start here for feedback

The shareable concept write-up lives in:

- **[docs/CONCEPT.md](docs/CONCEPT.md)** — full product / desktop / defaults write-up for outside critique  
- **[docs/FEEDBACK.md](docs/FEEDBACK.md)** — how to collect reviews and the build decision gate  

**Implementation is paused** until feedback is in and Matt gives an explicit build go-ahead.

## Locked direction (summary)

| Area | Choice |
|------|--------|
| Base | Kubuntu 26.04 LTS (Resolute), Plasma 6 |
| Theme | Breeze Dark + Ubuntu / Ubuntu Mono fonts |
| Panel | Left start panel |
| Windows | Left min/close only; double-click titlebar maximizes |
| Side shell | Plasma QML plasmoid; Good/Limited in-rail; one **Advanced** → System Settings; Handoff not on rail |
| Browser | Vivaldi (strip Firefox) |
| Office | Calligra (strip LibreOffice) |
| Music / video | Meridian / VLC |
| Video editor | Cinelerra GG Infinity (build `.deb` from source) |
| Store | AppGrid default; Discover stays (no Snap backend) |
| Other adds | Homebank, GDebi, Mint-style codecs |
| File manager | Dolphin (unchanged) |
| Snap/Flatpak/AppImage | Not on base; not blocked |

## Repo layout (early)

```
docs/           Concept write-up + feedback intake
plasmoids/      org.noxis.sideshell (scaffold)
```

Further packages (look-and-feel, defaults, ISO remaster) land after build go-ahead.

## License

TBD.
