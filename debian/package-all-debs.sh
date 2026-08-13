#!/bin/bash
set -euo pipefail

build_dir=$(realpath "${1:?缺少构建目录}")
source_dir=$(realpath "${2:-$(dirname "$0")/..}")
workspace_dir=$(dirname "$source_dir")
output_dir="${LIBX11_DEB_OUTPUT_DIR:-$workspace_dir/deb-packages}"
version="${LIBX11_DEB_VERSION:-2:1.8-1+xory1}"
filename_version=${version#*:}
arch=arm64
work_dir=$(mktemp -d "${TMPDIR:-/tmp}/libx11-deb.XXXXXX")
stage_dir="$work_dir/stage"
packages_dir="$work_dir/packages"

cleanup() { rm -rf "$work_dir"; }
trap cleanup EXIT

make -C "$build_dir" DESTDIR="$stage_dir" install
mkdir -p "$packages_dir" "$output_dir"
for package in libx11-6 libx11-xcb1 libx11-dev libx11-xcb-dev libx11-data; do
  rm -f "$output_dir/${package}_"*.deb
done

make_control() {
  local package=$1 architecture=$2 section=$3 depends=$4 description=$5
  local root="$packages_dir/$package"
  mkdir -p "$root/DEBIAN" "$root/usr/share/doc/$package"
  cat >"$root/DEBIAN/control" <<EOF
Package: $package
Version: $version
Architecture: $architecture
Maintainer: Xory Build <xory@localhost>
Section: $section
Priority: optional
Depends: $depends
Description: $description
 Cross-compiled libX11 1.8 with the thread-safety constructor enabled.
EOF
  cp "$source_dir/COPYING" "$root/usr/share/doc/$package/copyright"
}

move_path() {
  local package=$1 path=$2
  local src="$stage_dir/$path" dst="$packages_dir/$package/$path"
  [ -e "$src" ] || [ -L "$src" ] || { echo "缺少安装产物: /$path" >&2; exit 1; }
  mkdir -p "$(dirname "$dst")"
  mv "$src" "$dst"
}

move_tree() {
  local package=$1 path=$2
  local src="$stage_dir/$path" dst="$packages_dir/$package/$path"
  [ -d "$src" ] || { echo "缺少安装目录: /$path" >&2; exit 1; }
  mkdir -p "$(dirname "$dst")"
  mv "$src" "$dst"
}

make_control libx11-6 "$arch" libs 'libc6 (>= 2.34), libxcb1, libx11-data' \
  'X11 client-side library'
make_control libx11-xcb1 "$arch" libs "libc6 (>= 2.34), libx11-6 (= $version), libxcb1" \
  'Xlib/XCB interface library'
make_control libx11-dev "$arch" libdevel \
  "libx11-6 (= $version), libxau-dev, libxdmcp-dev, libxcb1-dev, x11proto-dev, xtrans-dev" \
  'X11 client-side library development files'
make_control libx11-xcb-dev "$arch" libdevel \
  "libx11-xcb1 (= $version), libx11-dev (= $version), libxcb1-dev" \
  'Xlib/XCB interface development files'
make_control libx11-data all x11 '' 'X11 client-side library data files'

libdir=usr/lib/aarch64-linux-gnu
move_path libx11-6 "$libdir/libX11.so.6.4.0"
move_path libx11-6 "$libdir/libX11.so.6"
move_path libx11-xcb1 "$libdir/libX11-xcb.so.1.0.0"
move_path libx11-xcb1 "$libdir/libX11-xcb.so.1"

move_path libx11-dev "$libdir/libX11.so"
move_path libx11-dev "$libdir/pkgconfig/x11.pc"
move_tree libx11-dev usr/include/X11
move_tree libx11-dev usr/share/man

move_path libx11-xcb-dev "$libdir/libX11-xcb.so"
move_path libx11-xcb-dev "$libdir/pkgconfig/x11-xcb.pc"
# Xlib-xcb.h belongs to libx11-xcb-dev in Ubuntu, while the remaining headers
# belong to libx11-dev.
mkdir -p "$packages_dir/libx11-xcb-dev/usr/include/X11"
mv "$packages_dir/libx11-dev/usr/include/X11/Xlib-xcb.h" \
  "$packages_dir/libx11-xcb-dev/usr/include/X11/Xlib-xcb.h"

move_tree libx11-data usr/share/X11
if [ -d "$stage_dir/usr/share/doc" ]; then move_tree libx11-data usr/share/doc; fi

# Debian deliberately does not ship libtool archives.  In a cross build these
# files also record the absolute sysroot path, so installing them would leak a
# server-only path into the target development environment.
rm -f "$stage_dir/$libdir/libX11.la" "$stage_dir/$libdir/libX11-xcb.la"

mapfile -t leftovers < <(find "$stage_dir" \( -type f -o -type l \) -print)
if ((${#leftovers[@]})); then
  echo '以下安装产物未分配到 deb:' >&2
  printf '  %s\n' "${leftovers[@]#$stage_dir}" >&2
  exit 1
fi

for package in libx11-6 libx11-xcb1; do
  cat >"$packages_dir/$package/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
ldconfig
EOF
  cp "$packages_dir/$package/DEBIAN/postinst" "$packages_dir/$package/DEBIAN/postrm"
  chmod 0755 "$packages_dir/$package/DEBIAN/postinst" "$packages_dir/$package/DEBIAN/postrm"
done

for package_root in "$packages_dir"/*; do
  package=$(basename "$package_root")
  package_arch=$arch
  [ "$package" = libx11-data ] && package_arch=all
  chmod 0755 "$package_root/DEBIAN"
  while IFS= read -r -d '' elf; do
    if file "$elf" | grep -q 'ELF'; then
      /mnt/jiangchangliang/toolchain/usr/bin/aarch64-linux-gnu-strip --strip-unneeded "$elf"
    fi
  done < <(find "$package_root/usr" -type f -print0)
  (cd "$package_root" && find usr -type f -exec md5sum {} + >DEBIAN/md5sums)
  dpkg-deb --root-owner-group --build "$package_root" \
    "$output_dir/${package}_${filename_version}_${package_arch}.deb" >/dev/null
done

echo "已生成全部 libX11 deb: $output_dir"
ls -1 "$output_dir"/libx11-*.deb
