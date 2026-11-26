# Vendored / built packages

Packages not reliably in Ubuntu 26.04 archives are built or vendored here.

## Cinelerra GG Infinity

- Official easy path is AppImage — **do not** seed AppImage on the base ISO.
- Build from upstream source into a `resolute`/26.04 `.deb` and place artifacts under `vendor/cinelerra/` (gitignored binaries OK).
- Helper: `scripts/build-cinelerra-deb.sh`

## Meridian / AppGrid

- If missing from archives, package or vendor `.deb`s here and depend on them from `noxis-default-apps`.
- Document upstream URL and version in each subdirectory `SOURCE.txt`.

## Vivaldi

- Prefer Vivaldi’s official APT repository on the remix image (see `iso/hooks/02-vivaldi-repo.sh`).
