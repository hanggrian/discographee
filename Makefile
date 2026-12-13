PREFIX ?= /tmp/discographee
GTK_BIN := $(PREFIX)/bin/discographee-devel
MACOS_APP := $(CURDIR)/macos/output/Build/Products/Debug/Discographee.app

RED := \033[31m
GREEN := \033[32m
YELLOW := \033[33m
RESET := \033[0m

define require_os
	@if [ "$$(uname -s)" != "$(1)" ]; then \
		printf "$(RED)Requires $(1), detected %s$(RESET)\n" "$$(uname -s)" >&2; \
		exit 1; \
	fi
endef

.PHONY: build-gtk run-gtk build-macos run-macos

build-gtk:
	$(call require_os,Linux)

	@printf "$(YELLOW)Building...$(RESET)\n"
	rm -rf gtk/output shared/src/output $(PREFIX)
	meson setup --prefix=$(PREFIX) shared/src shared/src/output
	meson compile -C shared/src/output
	meson install -C shared/src/output
	meson setup --prefix=$(PREFIX) -Ddevel=true gtk gtk/output
	meson compile -C gtk/output
	meson install -C gtk/output
	for icon in \
		"scalable/apps/com.hanggrian.Discographee.Devel.svg" \
		"symbolic/apps/com.hanggrian.Discographee.Devel-symbolic.svg"; do \
		install -Dm644 \
			"$(PREFIX)/share/icons/hicolor/$$icon" \
			"$$HOME/.local/share/icons/hicolor/$$icon"; \
	done
	install -Dm644 \
		"$(PREFIX)/share/applications/com.hanggrian.Discographee.Devel.desktop" \
		"$$HOME/.local/share/applications/com.hanggrian.Discographee.Devel.desktop"
	install -Dm644 \
		"$(PREFIX)/share/dbus-1/services/com.hanggrian.Discographee.Devel.service" \
		"$$HOME/.local/share/dbus-1/services/com.hanggrian.Discographee.Devel.service"
	if command -v gtk-update-icon-cache >/dev/null 2>&1; then \
		gtk-update-icon-cache -qtf "$$HOME/.local/share/icons/hicolor" || true; \
	fi
	if command -v update-desktop-database >/dev/null 2>&1; then \
		update-desktop-database -q "$$HOME/.local/share/applications" || true; \
	fi

run-gtk: build-gtk
	@printf "$(GREEN)Done!$(RESET)\n"
	XDG_DATA_DIRS="$(PREFIX)/share:$${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
		DISCOGRAPHEE_CORE_LIB="$(PREFIX)/lib/libdiscographee-core.so" \
		$(GTK_BIN) $(ARGS)

build-macos:
	$(call require_os,Darwin)

	@printf "$(YELLOW)Building...$(RESET)\n"
	xcodebuild \
		-project macos/Discographee.xcodeproj \
		-scheme Discographee \
		-configuration Debug \
		-derivedDataPath macos/output \
		build

run-macos: build-macos
	@printf "$(GREEN)Done!$(RESET)\n"
	open -a "$(MACOS_APP)" $(ARGS)
