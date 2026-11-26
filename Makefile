PREFIX ?= /usr
DESTDIR ?=
VERSION ?= 0.1.0

.PHONY: all install install-plasmoid install-laf install-defaults install-kwin package iso-docs clean

all:
	@echo "Noxis $(VERSION) — targets: install package iso-docs"

install: install-plasmoid install-laf install-defaults install-kwin

install-plasmoid:
	install -d $(DESTDIR)$(PREFIX)/share/plasma/plasmoids
	cp -a plasmoids/org.noxis.sideshell $(DESTDIR)$(PREFIX)/share/plasma/plasmoids/

install-laf:
	install -d $(DESTDIR)$(PREFIX)/share/plasma/look-and-feel
	cp -a look-and-feel/org.noxis.desktop $(DESTDIR)$(PREFIX)/share/plasma/look-and-feel/

install-defaults:
	install -d $(DESTDIR)/etc/xdg
	install -m 0644 defaults/mime/mimeapps.list $(DESTDIR)/etc/xdg/mimeapps.list
	install -d $(DESTDIR)$(PREFIX)/share/noxis/seed
	install -m 0644 defaults/seed/install.list defaults/seed/purge.list \
		$(DESTDIR)$(PREFIX)/share/noxis/seed/

install-kwin:
	install -d $(DESTDIR)$(PREFIX)/share/noxis
	install -m 0644 kwin/kwinrc $(DESTDIR)$(PREFIX)/share/noxis/kwinrc
	install -d $(DESTDIR)$(PREFIX)/bin
	install -m 0755 kwin/noxis-hotcorner.sh $(DESTDIR)$(PREFIX)/bin/noxis-hotcorner
	install -d $(DESTDIR)$(PREFIX)/share/kwin/scripts
	cp -a kwin/scripts/noxis-hotcorner $(DESTDIR)$(PREFIX)/share/kwin/scripts/

package:
	./scripts/build-debs.sh

iso-docs:
	@echo "See iso/README.md for remaster instructions"

clean:
	rm -rf packaging/debian/plasma-noxis-sideshell packaging/debian/noxis-* packaging/*.deb dist
