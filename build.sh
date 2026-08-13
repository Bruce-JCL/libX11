#!/bin/bash
set -euo pipefail

source_dir=$(cd "$(dirname "$0")" && pwd)
workspace_dir=$(dirname "$source_dir")
action="${1:-build}"
build_dir="${BUILD_DIR:-$source_dir/build-aarch64}"
sysroot=/mnt/jiangchangliang/sysroot
toolchain=/mnt/jiangchangliang/toolchain/usr/bin
toolchain_host_lib=/mnt/jiangchangliang/toolchain/usr/lib/x86_64-linux-gnu
host_tools="$workspace_dir/.build-tools/host/usr"

export PATH="$host_tools/bin:$PATH"
export LD_LIBRARY_PATH="$toolchain_host_lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export ACLOCAL_PATH="$host_tools/share/aclocal:$sysroot/usr/share/aclocal"
export PKG_CONFIG_SYSROOT_DIR="$sysroot"
export PKG_CONFIG_LIBDIR="$sysroot/usr/lib/aarch64-linux-gnu/pkgconfig:$sysroot/usr/lib/pkgconfig:$sysroot/usr/share/pkgconfig"
export CC="$toolchain/aarch64-linux-gnu-gcc-10"
export CXX="$toolchain/aarch64-linux-gnu-g++-10"
export AR="$toolchain/aarch64-linux-gnu-ar"
export RANLIB="$toolchain/aarch64-linux-gnu-ranlib"
export STRIP="$toolchain/aarch64-linux-gnu-strip"
export CPPFLAGS="--sysroot=$sysroot"
export CFLAGS="--sysroot=$sysroot -O2"
export LDFLAGS="--sysroot=$sysroot -B$sysroot/usr/lib/aarch64-linux-gnu/ -Wl,-rpath-link,$sysroot/usr/lib/aarch64-linux-gnu -Wl,-rpath-link,$sysroot/lib/aarch64-linux-gnu"
export CC_FOR_BUILD=cc

configure() {
  if [ ! -f "$source_dir/configure" ]; then
    (cd "$source_dir" && NOCONFIGURE=1 ./autogen.sh)
  fi
  if [ ! -f "$build_dir/Makefile" ]; then
    mkdir -p "$build_dir"
    (cd "$build_dir" && "$source_dir/configure" \
      --build=x86_64-pc-linux-gnu \
      --host=aarch64-linux-gnu \
      --prefix=/usr \
      --libdir=/usr/lib/aarch64-linux-gnu \
      --with-keysymdefdir="$sysroot/usr/include/X11" \
      --disable-static \
      --disable-specs \
      --without-xmlto \
      --without-fop \
      --without-xsltproc \
      --disable-malloc0returnsnull \
      --enable-thread-safety-constructor)
  fi
}

case "$action" in
  configure)
    configure
    ;;
  build)
    configure
    make -C "$build_dir" -j"$(nproc)"
    ;;
  deb)
    configure
    make -C "$build_dir" -j"$(nproc)"
    "$source_dir/debian/package-all-debs.sh" "$build_dir" "$source_dir"
    ;;
  *)
    echo "用法: $0 {configure|build|deb}"
    exit 1
    ;;
esac
