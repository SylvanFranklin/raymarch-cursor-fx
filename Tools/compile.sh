#!/bin/sh
# Compile one complete app/test slice. The header and library always come
# from the same Blood invocation, including in a standalone ./build.sh.
set -eu
arch=$1
rpath=$2
shift 2

case "$arch" in
  arm64) target=macos-arm64 ;;
  x86_64) target=macos-x64 ;;
  *) echo "Unsupported Cursor FX architecture: $arch" >&2; exit 1 ;;
esac

dir=".build/blood/$arch"
mkdir -p "$dir"
# The named targets respect MACOSX_DEPLOYMENT_TARGET. Full LTO resolves the
# cross-shard references that the Intel Mach-O backend cannot emit separately.
MACOSX_DEPLOYMENT_TARGET=14.0 BLOOD_CPU=generic "${BLOOD:-blood}" build cfx \
  --target "$target" --emit cdylib --lto full --rt-prefix cfx_rt \
  --emit-header "$dir/CursorFX.h" -o "$dir/libCursorFX.dylib"

swiftc -target "$arch-apple-macosx14.0" -import-objc-header "$dir/CursorFX.h" \
  -L "$dir" -lCursorFX -Xlinker -rpath -Xlinker "$rpath" "$@"
