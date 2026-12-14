PREFIX ?= /tmp/discographee
GTK_BIN := $(PREFIX)/bin/discographee-devel
BUILD_TYPE ?= debug
DEVEL ?= $(if $(filter release,$(BUILD_TYPE)),false,true)
GTK_APP_ID = $(if $(filter true,$(DEVEL)),com.hanggrian.Discographee.Devel,com.hanggrian.Discographee)
PACKAGE_DIR ?= $(CURDIR)/dist
PACKAGE_ROOT ?=
PACKAGE_VERSION ?= $(shell awk -F "'" '/version:/ {print $$2; exit}' gtk/meson.build)
PACKAGE_ARCH ?= $(shell uname -m)

ifeq ($(PACKAGE_ARCH),x86_64)
NFPM_ARCH = amd64
PACKAGE_DEB_ARCH = amd64
else ifeq ($(PACKAGE_ARCH),aarch64)
NFPM_ARCH = arm64
PACKAGE_DEB_ARCH = arm64
else ifneq ($(filter i386 i486 i586 i686,$(PACKAGE_ARCH)),)
NFPM_ARCH = 386
PACKAGE_DEB_ARCH = i386
else ifneq ($(filter armv6l armv7l,$(PACKAGE_ARCH)),)
NFPM_ARCH = arm
PACKAGE_DEB_ARCH = $(PACKAGE_ARCH)
else
NFPM_ARCH = $(PACKAGE_ARCH)
PACKAGE_DEB_ARCH = $(PACKAGE_ARCH)
endif
NFPM ?= nfpm

ifneq ($(BUILD_TYPE),debug)
ifneq ($(BUILD_TYPE),release)
$(error BUILD_TYPE must be either debug or release)
endif
endif

XCODE_CONFIGURATION = $(if $(filter release,$(BUILD_TYPE)),Release,Debug)
MACOS_APP = $(CURDIR)/macos/output/Build/Products/$(XCODE_CONFIGURATION)/Discographee.app
MACOS_DEPS := $(CURDIR)/macos/output/deps
MACOS_DEPLOYMENT_TARGET ?= 14.0
OS := $(shell uname -s)

RED := \033[31m
GREEN := \033[32m
YELLOW := \033[33m
RESET := \033[0m

define build_lib_gtk
@printf "$(YELLOW)Building lib...$(RESET)\n"
if [ -d lib/output ]; then \
	meson setup --reconfigure --buildtype=$(BUILD_TYPE) --prefix=$(PREFIX) lib lib/output; \
else \
	meson setup --buildtype=$(BUILD_TYPE) --prefix=$(PREFIX) lib lib/output; \
fi
meson compile -C lib/output
if [ -n "$(PACKAGE_ROOT)" ]; then \
	DESTDIR="$(PACKAGE_ROOT)" meson install -C lib/output; \
else \
	meson install -C lib/output; \
fi
endef

define build_app_gtk
@printf "$(YELLOW)Building app...$(RESET)\n"
if [ -d gtk/output ]; then \
	meson setup --reconfigure --buildtype=$(BUILD_TYPE) --prefix=$(PREFIX) -Ddevel=$(DEVEL) gtk gtk/output; \
else \
	meson setup --buildtype=$(BUILD_TYPE) --prefix=$(PREFIX) -Ddevel=$(DEVEL) gtk gtk/output; \
fi
meson compile -C gtk/output
if [ -n "$(PACKAGE_ROOT)" ]; then \
	DESTDIR="$(PACKAGE_ROOT)" meson install -C gtk/output; \
else \
	meson install -C gtk/output; \
	for icon in \
		"scalable/apps/$(GTK_APP_ID).svg" \
		"symbolic/apps/$(GTK_APP_ID)-symbolic.svg"; do \
		install -Dm644 \
			"$(PREFIX)/share/icons/hicolor/$$icon" \
			"$$HOME/.local/share/icons/hicolor/$$icon"; \
	done; \
	install -Dm644 \
		"$(PREFIX)/share/applications/$(GTK_APP_ID).desktop" \
		"$$HOME/.local/share/applications/$(GTK_APP_ID).desktop"; \
	install -Dm644 \
		"$(PREFIX)/share/dbus-1/services/$(GTK_APP_ID).service" \
		"$$HOME/.local/share/dbus-1/services/$(GTK_APP_ID).service"; \
	if command -v gtk-update-icon-cache >/dev/null 2>&1; then \
		gtk-update-icon-cache -qtf "$$HOME/.local/share/icons/hicolor" || true; \
	fi; \
	if command -v update-desktop-database >/dev/null 2>&1; then \
		update-desktop-database -q "$$HOME/.local/share/applications" || true; \
	fi; \
fi
endef

define build_lib_macos
@printf "$(YELLOW)Building lib...$(RESET)\n"
MACOS_DEPS="$(MACOS_DEPS)" MACOS_DEPLOYMENT_TARGET="$(MACOS_DEPLOYMENT_TARGET)" \
	macos/build-deps.sh
if [ -d lib/output-macos ]; then \
	PATH="/opt/homebrew/bin:$$PATH" \
	PKG_CONFIG_PATH="$(MACOS_DEPS)/lib/pkgconfig:$${PKG_CONFIG_PATH:-}" \
	meson setup --reconfigure \
		--buildtype=$(BUILD_TYPE) \
		-Ddefault_library=static -Dtests=disabled \
		-Dc_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		-Dcpp_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		lib lib/output-macos; \
else \
	PATH="/opt/homebrew/bin:$$PATH" \
	PKG_CONFIG_PATH="$(MACOS_DEPS)/lib/pkgconfig:$${PKG_CONFIG_PATH:-}" \
	meson setup \
		--buildtype=$(BUILD_TYPE) \
		-Ddefault_library=static -Dtests=disabled \
		-Dc_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		-Dcpp_args=-mmacosx-version-min=$(MACOS_DEPLOYMENT_TARGET) \
		lib lib/output-macos; \
fi
PKG_CONFIG_PATH="$(MACOS_DEPS)/lib/pkgconfig:$${PKG_CONFIG_PATH:-}" \
	meson compile -C lib/output-macos
endef

define build_app_macos
@printf "$(YELLOW)Building app...$(RESET)\n"
xcodebuild \
	-project macos/Discographee.xcodeproj \
	-scheme Discographee \
	-configuration $(XCODE_CONFIGURATION) \
	-derivedDataPath macos/output \
	build
endef

define test_gtk
@printf "$(YELLOW)Testing GTK app...$(RESET)\n"
$(build_lib_gtk)
$(build_app_gtk)
cd gtk && env \
	DISCOGRAPHEE_CORE_LIB="$(CURDIR)/lib/output/src/libdiscographee-core.so" \
	DISCOGRAPHEE_GRESOURCE="$(CURDIR)/gtk/output/src/discographee.gresource" \
	GSETTINGS_SCHEMA_DIR="$(CURDIR)/gtk/output/src" \
	uv run poe test
endef

define test_macos
@printf "$(YELLOW)Testing macOS app...$(RESET)\n"
$(build_lib_macos)
xcodebuild \
	-project macos/Discographee.xcodeproj \
	-scheme DiscographeeTests \
	-configuration $(XCODE_CONFIGURATION) \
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

.PHONY: clean build-core build package run test-core test

clean:
	@printf "$(YELLOW)Cleaning...$(RESET)\n"
	rm -rf gtk/output lib/output lib/output-macos macos/output $(PREFIX)

build-core:
	@if [ -n "$(PACKAGE_ROOT)" ]; then rm -rf "$(PACKAGE_ROOT)"; fi
	$(build_lib_recipe)

build: build-core
	$(build_app_recipe)

package: override BUILD_TYPE = release

run: override BUILD_TYPE = debug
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

ifeq ($(OS),Linux)
package: override PREFIX = /usr
package: override DEVEL = false
package: override PACKAGE_ROOT = $(CURDIR)/gtk/output/package-root
package: build
	@command -v "$(NFPM)" >/dev/null 2>&1 || { \
		printf "$(RED)nfpm is required to create Linux packages$(RESET)\n" >&2; \
		exit 1; \
	}
	@mkdir -p "$(PACKAGE_DIR)"
	rm -f "$(PACKAGE_ROOT)/usr/share/glib-2.0/schemas/gschemas.compiled"
	VERSION="$(PACKAGE_VERSION)" \
		PACKAGE_ROOT="$(PACKAGE_ROOT)" \
		PACKAGE_ARCH="$(NFPM_ARCH)" \
		$(NFPM) package --packager deb \
		--config packaging/nfpm.yaml \
		--target "$(PACKAGE_DIR)/discographee_$(PACKAGE_VERSION)_$(PACKAGE_DEB_ARCH).deb"
	VERSION="$(PACKAGE_VERSION)" \
		PACKAGE_ROOT="$(PACKAGE_ROOT)" \
		PACKAGE_ARCH="$(NFPM_ARCH)" \
		$(NFPM) package --packager rpm \
		--config packaging/nfpm.yaml \
		--target "$(PACKAGE_DIR)/discographee-$(PACKAGE_VERSION)-1.$(PACKAGE_ARCH).rpm"
	VERSION="$(PACKAGE_VERSION)" \
		PACKAGE_ROOT="$(PACKAGE_ROOT)" \
		PACKAGE_ARCH="$(NFPM_ARCH)" \
		$(NFPM) package --packager archlinux \
		--config packaging/nfpm.yaml \
		--target "$(PACKAGE_DIR)/discographee-$(PACKAGE_VERSION)-1-$(PACKAGE_ARCH).pkg.tar.zst"
else ifeq ($(OS),Darwin)
package: build
	@command -v hdiutil >/dev/null 2>&1 || { \
		printf "$(RED)hdiutil is required to create the macOS disk image$(RESET)\n" >&2; \
		exit 1; \
	}
	@mkdir -p "$(PACKAGE_DIR)"
	@stage=$$(mktemp -d); \
	trap 'rm -rf "$$stage"' EXIT; \
	ditto "$(MACOS_APP)" "$$stage/Discographee.app"; \
	ln -s /Applications "$$stage/Applications"; \
	hdiutil create -volname Discographee -srcfolder "$$stage" \
		-ov -format UDZO \
		"$(PACKAGE_DIR)/Discographee-$(PACKAGE_VERSION).dmg"
else
package: build
	$(call require_supported_os)
endif

test-core:
	@printf "$(YELLOW)Testing lib...$(RESET)\n"
	meson setup --buildtype=$(BUILD_TYPE) --prefix=$(PREFIX) lib lib/output
	meson test -C lib/output --print-errorlogs

test: test-core
	@printf "$(YELLOW)Testing app...$(RESET)\n"
	$(test_recipe)
