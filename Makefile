PREFIX ?= /tmp/discographee
GTK_BIN := $(PREFIX)/bin/discographee-devel
MACOS_APP := $(CURDIR)/macos/output/Build/Products/Debug/Discographee.app
OS := $(shell uname -s)

RED := \033[31m
GREEN := \033[32m
YELLOW := \033[33m
RESET := \033[0m

define build_gtk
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
endef

define build_macos
@printf "$(YELLOW)Building...$(RESET)\n"
xcodebuild \
	-project macos/Discographee.xcodeproj \
	-scheme Discographee \
	-configuration Debug \
	-derivedDataPath macos/output \
	build
endef

define require_supported_os
@printf "$(RED)Unsupported OS: %s$(RESET)\n" "$(OS)" >&2; exit 1
endef

ifeq ($(OS),Linux)
build_recipe = $(call build_gtk)
else ifeq ($(OS),Darwin)
build_recipe = $(call build_macos)
else
build_recipe = $(call require_supported_os)
endif

.PHONY: build run

build:
	$(build_recipe)

run: build
	@printf "$(GREEN)Done!$(RESET)\n"
	@case "$(OS)" in \
		Linux) \
			XDG_DATA_DIRS="$(PREFIX)/share:$${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
			DISCOGRAPHEE_CORE_LIB="$(PREFIX)/lib/libdiscographee-core.so" \
			$(GTK_BIN) $(ARGS) ;; \
		Darwin) \
			open -a "$(MACOS_APP)" $(ARGS) ;; \
		*) exit 1 ;; \
	esac
