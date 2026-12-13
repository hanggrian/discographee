PREFIX ?= /tmp/discographee
GTK_PYTHON ?= .venv/bin/python
GTK_BIN := $(PREFIX)/bin/discographee-devel
MACOS_APP := $(CURDIR)/macos/output/Build/Products/Debug/Discographee.app
MACOS_DEPS := $(CURDIR)/macos/output/deps
MACOS_DEPLOYMENT_TARGET ?= 14.0
OS := $(shell uname -s)

RED := \033[31m
GREEN := \033[32m
YELLOW := \033[33m
RESET := \033[0m

define build_lib_gtk
@printf "$(YELLOW)Building lib...$(RESET)\n"
if [ -d shared/output ]; then \
	meson setup --reconfigure --prefix=$(PREFIX) shared shared/output; \
else \
	meson setup --prefix=$(PREFIX) shared shared/output; \
fi
meson compile -C shared/output
meson install -C shared/output
endef

define build_app_gtk
@printf "$(YELLOW)Building app...$(RESET)\n"
if [ -d gtk/output ]; then \
	meson setup --reconfigure --prefix=$(PREFIX) -Ddevel=true gtk gtk/output; \
else \
	meson setup --prefix=$(PREFIX) -Ddevel=true gtk gtk/output; \
fi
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

define build_lib_macos
@printf "$(YELLOW)Building lib...$(RESET)\n"
MACOS_DEPS="$(MACOS_DEPS)" MACOS_DEPLOYMENT_TARGET="$(MACOS_DEPLOYMENT_TARGET)" \
	macos/build-deps.sh
if [ -d shared/output-macos ]; then \
	PATH="/opt/homebrew/bin:$$PATH" \
	PKG_CONFIG_PATH="$(MACOS_DEPS)/lib/pkgconfig:$${PKG_CONFIG_PATH:-}" \
	meson setup --reconfigure \
		-Ddefault_library=static -Dtests=disabled \
		-Dc_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		-Dcpp_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		shared shared/output-macos; \
else \
	PATH="/opt/homebrew/bin:$$PATH" \
	PKG_CONFIG_PATH="$(MACOS_DEPS)/lib/pkgconfig:$${PKG_CONFIG_PATH:-}" \
	meson setup \
		-Ddefault_library=static -Dtests=disabled \
		-Dc_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		-Dcpp_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		shared shared/output-macos; \
fi
PKG_CONFIG_PATH="$(MACOS_DEPS)/lib/pkgconfig:$${PKG_CONFIG_PATH:-}" \
	meson compile -C shared/output-macos
endef

define build_app_macos
@printf "$(YELLOW)Building app...$(RESET)\n"
xcodebuild \
	-project macos/Discographee.xcodeproj \
	-scheme Discographee \
	-configuration Debug \
	-derivedDataPath macos/output \
	build
endef

define test_gtk
@printf "$(YELLOW)Testing GTK app...$(RESET)\n"
$(build_lib_gtk)
$(build_app_gtk)
cd gtk && env \
	DISCOGRAPHEE_CORE_LIB="$(CURDIR)/shared/output/src/libdiscographee-core.so" \
	DISCOGRAPHEE_GRESOURCE="$(CURDIR)/gtk/output/src/discographee.gresource" \
	GSETTINGS_SCHEMA_DIR="$(CURDIR)/gtk/output/src" \
	$(GTK_PYTHON) -m pytest tests
endef

define test_macos
@printf "$(YELLOW)Testing macOS app...$(RESET)\n"
$(build_lib_macos)
xcodebuild \
	-project macos/Discographee.xcodeproj \
	-scheme DiscographeeTests \
	-configuration Debug \
	-derivedDataPath macos/output \
	-destination 'platform=macOS' \
	test
endef

define require_supported_os
@printf "$(RED)Unsupported OS: %s$(RESET)\n" "$(OS)" >&2; exit 1
endef

ifeq ($(OS),Linux)
build_lib_recipe = $(call build_lib_gtk)
build_app_recipe = $(call build_app_gtk)
test_recipe = $(call test_gtk)
else ifeq ($(OS),Darwin)
build_lib_recipe = $(call build_lib_macos)
build_app_recipe = $(call build_app_macos)
test_recipe = $(call test_macos)
else
build_lib_recipe = $(call require_supported_os)
build_app_recipe = $(call require_supported_os)
test_recipe = $(call require_supported_os)
endif

.PHONY: clean build-core build run test-core test

clean:
	@printf "$(YELLOW)Cleaning...$(RESET)\n"
	rm -rf gtk/output shared/output shared/output-macos macos/output $(PREFIX)

build-core:
	$(build_lib_recipe)

build: build-core
	$(build_app_recipe)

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

test-core:
	@printf "$(YELLOW)Testing lib...$(RESET)\n"
	meson setup --prefix=$(PREFIX) shared shared/output
	meson test -C shared/output --print-errorlogs

test: test-core
	@printf "$(YELLOW)Testing app...$(RESET)\n"
	$(test_recipe)
