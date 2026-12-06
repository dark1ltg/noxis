PREFIX ?= /usr
DESTDIR ?=
VERSION ?= $(shell v=$$(sed -n '1s/^[^(]*(\([^)]*\)).*/\1/p' packaging/debian/changelog 2>/dev/null); if [ -z "$$v" ]; then echo "ERROR: could not parse version from packaging/debian/changelog" >&2; exit 1; fi; echo "$$v")

.PHONY: all install install-plasmoid install-laf install-defaults install-kwin package iso-docs clean

all:
	@echo "Noxis $(VERSION) — targets: install package iso-docs"

install: install-plasmoid install-laf install-defaults install-kwin

install-plasmoid:
	install -d $(DESTDIR)$(PREFIX)/share/plasma/plasmoids
	cp -a plasmoids/org.noxis.sideshell $(DESTDIR)$(PREFIX)/share/plasma/plasmoids/
	install -d $(DESTDIR)$(PREFIX)/bin
	install -m 0755 defaults/bin/noxis-cc-helpers.sh $(DESTDIR)$(PREFIX)/bin/noxis-cc-helpers
	install -m 0755 kwin/noxis-hotcorner.sh $(DESTDIR)$(PREFIX)/bin/noxis-hotcorner
	install -m 0755 defaults/bin/noxis-sideshell-launch $(DESTDIR)$(PREFIX)/bin/noxis-sideshell-launch
	install -m 0755 defaults/bin/noxis-sideshell-dbus $(DESTDIR)$(PREFIX)/bin/noxis-sideshell-dbus
	install -d $(DESTDIR)$(PREFIX)/share/dbus-1/services
	install -m 0644 defaults/dbus-1/services/org.noxis.SideShell.service \
		$(DESTDIR)$(PREFIX)/share/dbus-1/services/org.noxis.SideShell.service
	install -d $(DESTDIR)$(PREFIX)/share/kwin/scripts
	cp -a kwin/scripts/noxis-hotcorner $(DESTDIR)$(PREFIX)/share/kwin/scripts/
	install -d $(DESTDIR)$(PREFIX)/share/noxis
	install -m 0644 defaults/kwin/pin-sideshell.js $(DESTDIR)$(PREFIX)/share/noxis/pin-sideshell.js
	install -d $(DESTDIR)/etc/xdg/autostart
	install -m 0644 defaults/autostart/noxis-sideshell-dbus.desktop $(DESTDIR)/etc/xdg/autostart/
	install -d $(DESTDIR)$(PREFIX)/share/applications
	install -m 0644 defaults/applications/noxis-sideshell.desktop $(DESTDIR)$(PREFIX)/share/applications/

install-laf:
	install -d $(DESTDIR)$(PREFIX)/share/plasma/look-and-feel
	cp -a look-and-feel/org.noxis.desktop $(DESTDIR)$(PREFIX)/share/plasma/look-and-feel/
	install -d $(DESTDIR)/etc/xdg $(DESTDIR)/etc/sddm.conf.d $(DESTDIR)/etc/skel/.config
	install -d $(DESTDIR)$(PREFIX)/share/noxis
	install -d $(DESTDIR)$(PREFIX)/bin
	install -d $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps
	install -d $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/places
	install -d $(DESTDIR)$(PREFIX)/share/pixmaps
	install -d $(DESTDIR)$(PREFIX)/share/plymouth/themes
	install -d $(DESTDIR)$(PREFIX)/share/konsole
	install -d $(DESTDIR)$(PREFIX)/share/sddm/themes/breeze
	install -d $(DESTDIR)$(PREFIX)/share/noxis/calamares-branding
	# Match .deb packaging: diverted/templated files stay as .in under /usr/share/noxis.
	install -m 0644 defaults/xdg/kdeglobals $(DESTDIR)$(PREFIX)/share/noxis/kdeglobals.in
	install -m 0644 defaults/xdg/kcm-about-distrorc $(DESTDIR)$(PREFIX)/share/noxis/kcm-about-distrorc.in
	install -m 0644 defaults/xdg/kicker-extra-favoritesrc $(DESTDIR)$(PREFIX)/share/noxis/kicker-extra-favoritesrc.in
	install -m 0644 defaults/xdg/plasmarc defaults/xdg/kded5rc \
		defaults/xdg/plasma-welcomerc defaults/xdg/kscreenlockerrc \
		defaults/xdg/ksplashrc defaults/xdg/konsolerc \
		$(DESTDIR)/etc/xdg/
	install -m 0644 defaults/sddm/30-noxis.conf $(DESTDIR)/etc/sddm.conf.d/30-noxis.conf
	install -m 0644 defaults/sddm/theme.conf.user $(DESTDIR)$(PREFIX)/share/sddm/themes/breeze/theme.conf.user
	install -m 0644 defaults/branding/noxis-logo.svg $(DESTDIR)$(PREFIX)/share/noxis/noxis-logo.svg
	install -m 0644 defaults/branding/noxis-logo-512.png $(DESTDIR)$(PREFIX)/share/noxis/noxis-logo-512.png
	install -m 0644 defaults/branding/noxis-logo-86.png $(DESTDIR)$(PREFIX)/share/noxis/noxis-logo-86.png
	install -m 0644 defaults/branding/noxis-start-here.svg $(DESTDIR)$(PREFIX)/share/noxis/noxis-start-here.svg
	install -m 0644 defaults/branding/noxis-login-bg.png $(DESTDIR)$(PREFIX)/share/noxis/noxis-login-bg.png
	install -m 0644 defaults/branding/noxis-logo.svg $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/noxis-logo.svg
	install -m 0644 defaults/branding/noxis-start-here.svg $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/places/start-here-noxis.svg
	install -m 0644 defaults/branding/noxis-logo-512.png $(DESTDIR)$(PREFIX)/share/pixmaps/noxis-logo.png
	cp -a defaults/plymouth/noxis-logo $(DESTDIR)$(PREFIX)/share/plymouth/themes/
	cp -a defaults/plymouth/noxis-text $(DESTDIR)$(PREFIX)/share/plymouth/themes/
	cp -a defaults/calamares/branding/noxis/. $(DESTDIR)$(PREFIX)/share/noxis/calamares-branding/
	install -m 0644 defaults/konsole/Noxis.profile $(DESTDIR)$(PREFIX)/share/konsole/Noxis.profile
	install -m 0755 defaults/bin/noxis-installer-prompt $(DESTDIR)$(PREFIX)/bin/noxis-installer-prompt
	install -m 0644 kwin/kwinrc $(DESTDIR)/etc/skel/.config/kwinrc
	install -m 0644 kwin/kwinrc $(DESTDIR)$(PREFIX)/share/noxis/kwinrc
	install -d $(DESTDIR)/etc/xdg/autostart
	install -m 0644 defaults/autostart/org.kde.plasma-welcome.desktop \
		defaults/autostart/plasma-welcome.desktop $(DESTDIR)/etc/xdg/autostart/

install-defaults:
	install -d $(DESTDIR)/etc/xdg
	install -m 0644 defaults/mime/mimeapps.list $(DESTDIR)/etc/xdg/mimeapps.list
	install -d $(DESTDIR)$(PREFIX)/share/noxis/seed
	install -m 0644 defaults/seed/install.list defaults/seed/purge.list \
		$(DESTDIR)$(PREFIX)/share/noxis/seed/

install-kwin:
	install -d $(DESTDIR)$(PREFIX)/share/noxis
	install -m 0644 kwin/kwinrc $(DESTDIR)$(PREFIX)/share/noxis/kwinrc

package:
	./scripts/build-debs.sh

iso-docs:
	@echo "See iso/README.md for remaster instructions"

clean:
	rm -rf packaging/debian/plasma-noxis-sideshell \
		packaging/debian/noxis-look-and-feel \
		packaging/debian/noxis-default-apps \
		packaging/debian/noxis-desktop \
		packaging/*.deb
	# Preserve dist/vendor; remove only staged package trees and built debs at dist root.
	@if [ -d dist ]; then \
		find dist -mindepth 1 -maxdepth 1 ! -name vendor -exec rm -rf {} + ; \
	fi
