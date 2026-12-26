#!/bin/sh
# Same deployment target and generated C interface for apps and test hosts.
set -eu
arch=$1
dir=$2
rpath=$3
shift 3

lipo "$dir/libCursorFX.dylib" -verify_arch "$arch"
swiftc -target "$arch-apple-macosx14.0" -import-objc-header "$dir/CursorFX.h" \
  -L "$dir" -lCursorFX -Xlinker -rpath -Xlinker "$rpath" "$@"
