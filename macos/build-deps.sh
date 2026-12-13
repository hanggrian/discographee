#!/bin/sh
# Builds static TagLib and jansson for the app's deployment target. The macOS
# app links no Homebrew dylibs and stays warning-free at 14.0.
set -eu

PREFIX="${MACOS_DEPS:?MACOS_DEPS must point at the install prefix}"
DEPLOYMENT_TARGET="${MACOS_DEPLOYMENT_TARGET:-14.0}"
TAGLIB_VERSION="2.3.2"
JANSSON_VERSION="2.15.1"
SRC="$PREFIX/src"

# cmake comes from Homebrew
export PATH="/opt/homebrew/bin:$PATH"

if [ -f "$PREFIX/lib/libtag.a" ] && [ -f "$PREFIX/lib/libjansson.a" ]; then
	exit 0
fi

mkdir -p "$SRC"

fetch() {
	[ -f "$2" ] || curl -fsSL "$1" -o "$2"
}

fetch \
	"https://github.com/taglib/taglib/releases/download/v$TAGLIB_VERSION/taglib-$TAGLIB_VERSION.tar.gz" \
	"$SRC/taglib.tar.gz"
fetch \
	"https://github.com/akheron/jansson/releases/download/v$JANSSON_VERSION/jansson-$JANSSON_VERSION.tar.gz" \
	"$SRC/jansson.tar.gz"

rm -rf "$SRC/taglib" "$SRC/jansson" "$SRC/taglib-build" "$SRC/jansson-build"
mkdir -p "$SRC/taglib" "$SRC/jansson"
tar xzf "$SRC/taglib.tar.gz" -C "$SRC/taglib" --strip-components=1
tar xzf "$SRC/jansson.tar.gz" -C "$SRC/jansson" --strip-components=1

cmake \
  -S "$SRC/taglib" \
  -B "$SRC/taglib-build" \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_OSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" \
	-DBUILD_SHARED_LIBS=OFF \
	-DBUILD_TESTING=OFF \
	-DCMAKE_INSTALL_PREFIX="$PREFIX"
cmake --build "$SRC/taglib-build" --parallel
cmake --install "$SRC/taglib-build"

cmake \
  -S "$SRC/jansson" \
  -B "$SRC/jansson-build" \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_OSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" \
	-DJANSSON_BUILD_SHARED_LIBS=OFF \
	-DJANSSON_EXAMPLES=OFF \
	-DJANSSON_BUILD_DOCS=OFF \
	-DJANSSON_WITHOUT_TESTS=ON \
	-DCMAKE_INSTALL_PREFIX="$PREFIX"
cmake --build "$SRC/jansson-build" --parallel
cmake --install "$SRC/jansson-build"
