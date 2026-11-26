# Noxis roadmap (folded from concept)

This document is the **main remix plan in-repo**, folded from [CONCEPT.md](./CONCEPT.md). It does **not** replace external feedback; it records locked decisions so a later build has a single source of truth in the repository.

**Gate:** No packaging/ISO/plasmoid implementation beyond scaffolding until [FEEDBACK.md](./FEEDBACK.md) decision gate is satisfied and Matt gives explicit build go-ahead.

## Locked product decisions

1. **Name:** Noxis (night-sky theme; Meridian-aligned naming)  
2. **Base:** Kubuntu 26.04 LTS Resolute Raccoon  
3. **Plasma-first:** use stock Plasma/KWin/services; side shell is UI veneer only  
4. **Side shell hierarchy:**  
   - Rail = Good + Limited only (what the plasmoid can handle)  
   - One **Advanced settings** button → System Settings for Limited overflow + all Handoff  
   - No empty Handoff rail categories  
5. **Wallpaper/themes in sidebar:** installed selectable set only; get-more via Advanced  
6. **Chrome:** left panel; Breeze Dark; Ubuntu fonts; left min/close; dblclick maximize; BR hot corner  
7. **Defaults:** Vivaldi, Calligra, Meridian, VLC, Cinelerra GG (source-built `.deb`), AppGrid, Homebank, GDebi, codecs; keep other Kubuntu defaults including Dolphin + Discover (no Snap backend)  
8. **Snap:** omit `snapd`, Snap Store, snap apps, Discover Snap integration from base; do not apt-block reinstall  

## Build phases (after go-ahead)

1. Complete `org.noxis.sideshell` (Good bindings, Limited basics, Advanced handoff, Raven Home)  
2. `noxis-look-and-feel` + KWin defaults + hot corner  
3. `noxis-default-apps` seed/MIME + Snap purge hooks  
4. Debian metapackage `noxis-desktop`  
5. ISO remaster scripts against Kubuntu 26.04; Cinelerra `.deb` from source  

## Feedback fold-in

When reviews arrive, update CONCEPT.md if product direction changes, then sync this ROADMAP. Until then, CONCEPT + this file are aligned and ready for a build kickoff message.
