# Noxis

**Noxis** is a private Kubuntu 26.04 LTS remix: APT-first Plasma desktop with a Deepin-styled side shell, curated defaults, and no Snap stack on the base image.

## Status

Private / early development. Source of truth for packaging and the `org.noxis.sideshell` plasmoid lives here.

## Highlights (planned)

- Plasma-first side shell (Good / Limited controls in-sidebar; one **Advanced** button opens System Settings)
- Left start panel, Breeze Dark, Ubuntu fonts, left min/close window buttons
- Defaults: Vivaldi, AppGrid, Meridian, VLC, Cinelerra GG (built as `.deb`), Calligra, Homebank, GDebi, media codecs
- No `snapd` / Snap Store / snap apps / Discover Snap backend on the base image (not blocked for later install)

## Layout

- `plasmoids/org.noxis.sideshell/` — Control Center–style Plasma plasmoid
- More packages (look-and-feel, defaults, ISO remaster) landing as development continues

## License

TBD.
