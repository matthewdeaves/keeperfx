#!/bin/bash
# Build every KeeperFX dependency from source as universal (arm64 + x86_64)
# static libraries, for a release .app that runs on Apple Silicon and Intel Macs.
#
#   tools/build_macos_universal_deps.sh      -> deps/macos-universal/{include,lib,lib/pkgconfig}
#   make -f macos.mk UNIVERSAL=1             -> bin/keeperfx (arm64 + x86_64)
#
# Homebrew is used only for build tools (cmake, pkg-config). Its libraries are
# arm64-only and built for the build machine's macOS, so none are linked.
# MACOSX_DEPLOYMENT_TARGET sets the oldest macOS the app runs on.
#
# Versions follow the Homebrew formulae used by the arm64-only build (macos.mk).
# curl is built here (with mbedTLS) instead of using the system libcurl, because
# the websocket API KeeperFX's matchmaking uses is missing from older macOS libcurl.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
P="${PREFIX:-$ROOT/deps/macos-universal}"
SRC="${SRCDIR:-$ROOT/deps/macos-universal-src}"
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-11.0}"
ARCHS=(arm64 x86_64)
JOBS="$(sysctl -n hw.ncpu)"

SDL3_VER=3.4.22
SDL3_IMAGE_VER=3.4.10
SDL3_MIXER_VER=3.2.6
OPENAL_VER=1.25.2
SPNG_VER=0.7.4
ZLIB_VER=1.4             # for minizip (contrib/minizip); libz itself is the system one
MINIUPNPC_VER=2.3.5
NATPMP_VER=20230423
LUAJIT_REF=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
FFMPEG_VER=9.1
MBEDTLS_VER=3.6.5
CURL_VER=8.23.0

mkdir -p "$P/include" "$P/lib/pkgconfig" "$SRC"

# fetch <url> <dir-name-after-extract>
fetch() {
    local url="$1" dir="$2" file
    file="$SRC/$(basename "${url%%\?*}")"
    case "$file" in *download.php) file="$SRC/$dir.tar.gz" ;; esac
    [ -f "$file" ] || curl -fL --retry 3 -o "$file" "$url"
    if [ ! -d "$SRC/$dir" ]; then
        tar -xf "$file" -C "$SRC"
    fi
}

CMAKE_COMMON=(
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64"
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET"
    -DCMAKE_INSTALL_PREFIX="$P"
    -DCMAKE_PREFIX_PATH="$P"
    -DCMAKE_FIND_ROOT_PATH="$P"
    -DCMAKE_IGNORE_PREFIX_PATH=/opt/homebrew
    -DBUILD_SHARED_LIBS=OFF
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON
)

# cmake_build <srcdir> [cmake args...]
cmake_build() {
    local s="$1"; shift
    rm -rf "$s/_build"
    cmake -S "$s" -B "$s/_build" "${CMAKE_COMMON[@]}" "$@" >/dev/null
    cmake --build "$s/_build" -j"$JOBS" >/dev/null
    cmake --install "$s/_build" >/dev/null
}

UNIV="-arch arm64 -arch x86_64 -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET -O2"

done_mark() { [ -f "$P/.built-$1" ]; }
mark() { touch "$P/.built-$1"; echo "   ok"; }

echo "== SDL3 $SDL3_VER"
if ! done_mark sdl3; then
    fetch "https://github.com/libsdl-org/SDL/releases/download/release-$SDL3_VER/SDL3-$SDL3_VER.tar.gz" "SDL3-$SDL3_VER"
    cmake_build "$SRC/SDL3-$SDL3_VER" -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
    mark sdl3
fi

echo "== SDL3_image $SDL3_IMAGE_VER (ImageIO backend, no external codecs)"
if ! done_mark sdl3_image; then
    fetch "https://github.com/libsdl-org/SDL_image/releases/download/release-$SDL3_IMAGE_VER/SDL3_image-$SDL3_IMAGE_VER.tar.gz" "SDL3_image-$SDL3_IMAGE_VER"
    cmake_build "$SRC/SDL3_image-$SDL3_IMAGE_VER" \
        -DSDLIMAGE_VENDORED=OFF -DSDLIMAGE_DEPS_SHARED=OFF -DSDLIMAGE_BACKEND_IMAGEIO=ON \
        -DSDLIMAGE_AVIF=OFF -DSDLIMAGE_JXL=OFF -DSDLIMAGE_TIF=OFF -DSDLIMAGE_WEBP=OFF \
        -DSDLIMAGE_SAMPLES=OFF -DSDLIMAGE_TESTS=OFF
    mark sdl3_image
fi

echo "== SDL3_mixer $SDL3_MIXER_VER (built-in decoders only)"
if ! done_mark sdl3_mixer; then
    fetch "https://github.com/libsdl-org/SDL_mixer/releases/download/release-$SDL3_MIXER_VER/SDL3_mixer-$SDL3_MIXER_VER.tar.gz" "SDL3_mixer-$SDL3_MIXER_VER"
    cmake_build "$SRC/SDL3_mixer-$SDL3_MIXER_VER" \
        -DSDLMIXER_VENDORED=OFF -DSDLMIXER_DEPS_SHARED=OFF \
        -DSDLMIXER_OPUS=OFF -DSDLMIXER_MOD=OFF -DSDLMIXER_MOD_XMP=OFF -DSDLMIXER_MIDI_FLUIDSYNTH=OFF \
        -DSDLMIXER_WAVPACK=OFF -DSDLMIXER_GME=OFF \
        -DSDLMIXER_VORBIS_VORBISFILE=OFF -DSDLMIXER_VORBIS_STB=ON \
        -DSDLMIXER_FLAC_LIBFLAC=OFF -DSDLMIXER_FLAC_DRFLAC=ON \
        -DSDLMIXER_MP3_MPG123=OFF -DSDLMIXER_MP3_DRMP3=ON \
        -DSDLMIXER_SAMPLES=OFF -DSDLMIXER_TESTS=OFF
    mark sdl3_mixer
fi

echo "== openal-soft $OPENAL_VER"
if ! done_mark openal; then
    fetch "https://openal-soft.org/openal-releases/openal-soft-$OPENAL_VER.tar.bz2" "openal-soft-$OPENAL_VER"
    cmake_build "$SRC/openal-soft-$OPENAL_VER" -DLIBTYPE=STATIC -DALSOFT_UTILS=OFF -DALSOFT_EXAMPLES=OFF \
        -DALSOFT_TESTS=OFF -DALSOFT_INSTALL_EXAMPLES=OFF -DALSOFT_INSTALL_UTILS=OFF -DALSOFT_BACKEND_PORTAUDIO=OFF \
        -DALSOFT_BACKEND_PULSEAUDIO=OFF -DALSOFT_BACKEND_JACK=OFF -DALSOFT_BACKEND_SDL2=OFF -DALSOFT_BACKEND_SDL3=OFF \
        -DHAVE_WFUNCTION_EFFECTS=OFF  # new clang rejects its CoreAudio lambdas
    mark openal
fi

echo "== libspng $SPNG_VER"
if ! done_mark spng; then
    fetch "https://github.com/randy408/libspng/archive/refs/tags/v$SPNG_VER.tar.gz" "libspng-$SPNG_VER"
    cmake_build "$SRC/libspng-$SPNG_VER" -DSPNG_SHARED=OFF -DSPNG_STATIC=ON -DBUILD_EXAMPLES=OFF
    # libspng names its static pc file libspng_static.pc; macos.mk asks for "spng".
    for pc in "$P/lib/pkgconfig/libspng_static.pc" "$P/lib/pkgconfig/libspng.pc"; do
        [ -f "$pc" ] && { sed -e 's/-lspng\b/-lspng_static/' "$pc" > "$P/lib/pkgconfig/spng.pc"; break; }
    done
    [ -f "$P/lib/libspng_static.a" ] && sed -i '' -e 's/-lspng_static_static/-lspng_static/; s/-lspng$/-lspng_static/; s/-lspng /-lspng_static /' "$P/lib/pkgconfig/spng.pc"
    mark spng
fi

echo "== minizip (zlib $ZLIB_VER contrib)"
if ! done_mark minizip; then
    fetch "https://zlib.net/zlib-$ZLIB_VER.tar.gz" "zlib-$ZLIB_VER"
    M="$SRC/zlib-$ZLIB_VER/contrib/minizip"
    rm -f "$M"/*.o
    ( cd "$M" && for f in ioapi.c unzip.c zip.c; do clang $UNIV -I"$SRC/zlib-$ZLIB_VER" -c "$f"; done )
    libtool -static -o "$P/lib/libminizip.a" "$M"/ioapi.o "$M"/unzip.o "$M"/zip.o
    mkdir -p "$P/include/minizip"
    cp "$M"/ioapi.h "$M"/unzip.h "$M"/zip.h "$M"/ints.h "$P/include/minizip/"
    cat > "$P/lib/pkgconfig/minizip.pc" <<EOF
prefix=$P
Name: minizip
Description: zip/unzip (zlib contrib)
Version: $ZLIB_VER
Cflags: -I\${prefix}/include -I\${prefix}/include/minizip
Libs: -L\${prefix}/lib -lminizip -lz
EOF
    mark minizip
fi

echo "== miniupnpc $MINIUPNPC_VER"
if ! done_mark miniupnpc; then
    fetch "https://github.com/miniupnp/miniupnp/releases/download/miniupnpc_${MINIUPNPC_VER//./_}/miniupnpc-$MINIUPNPC_VER.tar.gz" "miniupnpc-$MINIUPNPC_VER"
    cmake_build "$SRC/miniupnpc-$MINIUPNPC_VER" -DUPNPC_BUILD_SHARED=OFF -DUPNPC_BUILD_STATIC=ON \
        -DUPNPC_BUILD_TESTS=OFF -DUPNPC_BUILD_SAMPLE=OFF
    mark miniupnpc
fi

echo "== libnatpmp $NATPMP_VER"
if ! done_mark natpmp; then
    fetch "https://miniupnp.tuxfamily.org/files/download.php?file=libnatpmp-$NATPMP_VER.tar.gz" "libnatpmp-$NATPMP_VER"
    N="$SRC/libnatpmp-$NATPMP_VER"
    rm -f "$N"/*.o
    ( cd "$N" && for f in natpmp.c getgateway.c; do clang $UNIV -DENABLE_STRNATPMPERR -DNATPMP_STATICLIB -c "$f"; done )
    libtool -static -o "$P/lib/libnatpmp.a" "$N"/natpmp.o "$N"/getgateway.o
    mkdir -p "$P/include/natpmp"
    cp "$N"/natpmp.h "$N"/natpmp_declspec.h "$P/include/"
    cp "$N"/natpmp.h "$N"/natpmp_declspec.h "$P/include/natpmp/"
    mark natpmp
fi

echo "== LuaJIT ${LUAJIT_REF:0:12} (per arch, then lipo)"
if ! done_mark luajit; then
    fetch "https://github.com/LuaJIT/LuaJIT/archive/$LUAJIT_REF.tar.gz" "LuaJIT-$LUAJIT_REF"
    L="$SRC/LuaJIT-$LUAJIT_REF"
    libs=()
    for a in "${ARCHS[@]}"; do
        make -C "$L" clean >/dev/null
        make -C "$L" -j"$JOBS" amalg BUILDMODE=static CC=clang HOST_CC="clang" \
            TARGET_FLAGS="-arch $a" XCFLAGS="" >/dev/null
        cp "$L/src/libluajit.a" "$SRC/libluajit-$a.a"
        libs+=("$SRC/libluajit-$a.a")
    done
    lipo -create "${libs[@]}" -output "$P/lib/libluajit-5.1.a"
    mkdir -p "$P/include/luajit-2.1"
    cp "$L"/src/{lua.h,lualib.h,lauxlib.h,luaconf.h,lua.hpp,luajit.h} "$P/include/luajit-2.1/"
    cat > "$P/lib/pkgconfig/luajit.pc" <<EOF
prefix=$P
Name: LuaJIT
Description: Just-in-time compiler for Lua
Version: 2.1
Cflags: -I\${prefix}/include/luajit-2.1
Libs: -L\${prefix}/lib -lluajit-5.1
EOF
    mark luajit
fi

echo "== FFmpeg $FFMPEG_VER (Smacker + WAV only; per arch, then lipo)"
if ! done_mark ffmpeg; then
    fetch "https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VER.tar.xz" "ffmpeg-$FFMPEG_VER"
    F="$SRC/ffmpeg-$FFMPEG_VER"
    for a in "${ARCHS[@]}"; do
        B="$SRC/ffmpeg-build-$a"; rm -rf "$B"; mkdir -p "$B"
        ( cd "$B" && "$F/configure" --prefix="$SRC/ffmpeg-$a" \
            --enable-cross-compile --arch="$a" --target-os=darwin \
            --cc="clang -arch $a" --extra-cflags="-mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET" \
            --extra-ldflags="-arch $a -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET" \
            --enable-static --disable-shared --disable-programs --disable-doc \
            --disable-network --disable-autodetect --disable-everything --disable-x86asm \
            --disable-swscale --disable-avfilter --disable-avdevice \
            --enable-avformat --enable-avcodec --enable-swresample \
            --enable-protocol=file --enable-demuxer=smacker,wav \
            --enable-decoder=smacker,smackaud,pcm_s16le,pcm_u8 >/dev/null \
          && make -j"$JOBS" >/dev/null && make install >/dev/null )
    done
    for l in libavformat libavcodec libswresample libavutil; do
        lipo -create "$SRC/ffmpeg-arm64/lib/$l.a" "$SRC/ffmpeg-x86_64/lib/$l.a" -output "$P/lib/$l.a"
        sed -e "s|^prefix=.*|prefix=$P|" -e "s|$SRC/ffmpeg-arm64|$P|g" "$SRC/ffmpeg-arm64/lib/pkgconfig/$l.pc" > "$P/lib/pkgconfig/$l.pc"
    done
    rm -rf "$P/include/libavformat" "$P/include/libavcodec" "$P/include/libswresample" "$P/include/libavutil"
    cp -R "$SRC/ffmpeg-arm64/include/"* "$P/include/"
    # config headers differ per arch only in values KeeperFX does not include
    mark ffmpeg
fi

echo "== mbedTLS $MBEDTLS_VER"
if ! done_mark mbedtls; then
    fetch "https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-$MBEDTLS_VER/mbedtls-$MBEDTLS_VER.tar.bz2" "mbedtls-$MBEDTLS_VER"
    cmake_build "$SRC/mbedtls-$MBEDTLS_VER" -DENABLE_PROGRAMS=OFF -DENABLE_TESTING=OFF \
        -DUSE_SHARED_MBEDTLS_LIBRARY=OFF -DUSE_STATIC_MBEDTLS_LIBRARY=ON
    mark mbedtls
fi

echo "== curl $CURL_VER (mbedTLS, websockets, system CA bundle)"
if ! done_mark curl; then
    fetch "https://curl.se/download/curl-$CURL_VER.tar.xz" "curl-$CURL_VER"
    cmake_build "$SRC/curl-$CURL_VER" -DCURL_USE_MBEDTLS=ON -DCURL_USE_OPENSSL=OFF \
        -DCURL_CA_BUNDLE=/etc/ssl/cert.pem -DCURL_CA_PATH=none \
        -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF -DBUILD_LIBCURL_DOCS=OFF -DBUILD_MISC_DOCS=OFF \
        -DENABLE_CURL_MANUAL=OFF -DCURL_USE_LIBPSL=OFF -DCURL_USE_LIBSSH2=OFF -DUSE_NGHTTP2=OFF \
        -DUSE_LIBIDN2=OFF -DCURL_BROTLI=OFF -DCURL_ZSTD=OFF -DENABLE_WEBSOCKETS=ON \
        -DCURL_DISABLE_LDAP=ON -DCURL_USE_GSSAPI=OFF
    mark curl
fi

# curl's and minizip's .pc files require zlib; use the system libz.
cat > "$P/lib/pkgconfig/zlib.pc" <<'PC'
Name: zlib
Description: system zlib
Version: 1.2.12
Libs: -lz
Cflags:
PC

echo "== checking every static library is universal"
bad=0
for a in "$P"/lib/*.a; do
    archs="$(lipo -archs "$a" 2>/dev/null || true)"
    case " $archs " in *" arm64 "*) ;; *) echo "   missing arm64: $a ($archs)"; bad=1 ;; esac
    case " $archs " in *" x86_64 "*) ;; *) echo "   missing x86_64: $a ($archs)"; bad=1 ;; esac
done
[ "$bad" = 0 ] || exit 1
echo "Done: $P (macOS $MACOSX_DEPLOYMENT_TARGET+, arm64 + x86_64)"
