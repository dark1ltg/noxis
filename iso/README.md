# Noxis ISO remaster

Build a Noxis live/install ISO from **Kubuntu 26.04.1 LTS** using Cubic or these hooks.

## Prerequisites

- Kubuntu or Ubuntu 26.04.1 host with ~20GB free
- [Cubic](https://github.com/PJ-Singh-001/Cubic) **or** `xorriso`, `squashfs-tools`, `rsync`
- Noxis `.deb`s from `../scripts/build-debs.sh` (and Cinelerra when ready). Current packaging version comes from `packaging/debian/changelog`.

## Cubic (recommended)

1. Start Cubic; select the official Kubuntu 26.04.1 desktop ISO.
2. In the chroot terminal, copy in `dist/*.deb` and run **in this order**:
   ```bash
   apt-get update
   apt-get install -y ./plasma-noxis-sideshell_*.deb ./noxis-look-and-feel_*.deb \
     ./noxis-default-apps_*.deb ./noxis-desktop_*.deb
   # Vivaldi BEFORE purge so Firefox is never removed first
   bash /path/to/iso/hooks/02-vivaldi-repo.sh
   bash /path/to/iso/hooks/01-purge-snap.sh
   bash /path/to/iso/hooks/03-seed-defaults.sh
   bash /path/to/iso/hooks/04-apply-look-and-feel.sh
   # Live prompt, casper/os-release identity, Calamares branding
   bash /path/to/iso/hooks/05-live-identity.sh
   ```
3. Ensure apt components include `main restricted universe multiverse`.
4. Generate the ISO; rename to `noxis-26.04.1-amd64.iso`.

## Unattended remaster (this repo)

```bash
# Build .debs, then as root:
sudo ./iso/scripts/remaster.sh /path/to/kubuntu-26.04.1-desktop-amd64.iso /path/to/workdir
# → workdir/noxis-26.04.1-amd64.iso
```

Boot layout (EFI/MBR) is taken from the **source** ISO via
`iso/scripts/xorriso-from-source.py` — do not hardcode partition intervals.

Checklist-only helper:

```bash
./iso/scripts/remaster-stub.sh /path/to/kubuntu-26.04.1-desktop-amd64.iso
```

Requires root, `squashfs-tools`, `xorriso`, and network inside the chroot for APT/Vivaldi. Does not need an `iso9660` kernel module (uses `xorriso -osirrox`).

## Seed / purge lists

- `../defaults/seed/install.list`
- `../defaults/seed/purge.list`
