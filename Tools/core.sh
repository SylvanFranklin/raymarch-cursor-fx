#!/bin/sh
# A self-contained C header and matching Blood dylib for a single host or
# both Mac architectures. Keep all compiler outputs local to this checkout.
set -eu
cd "$(dirname "$0")/.."

build_slice() {
  case "$1" in
    arm64) target=macos-arm64 ;;
    x86_64) target=macos-x64 ;;
    *) echo "Unsupported Cursor FX architecture: $1" >&2; exit 1 ;;
  esac
  dir=".build/blood/$1"
  mkdir -p "$dir"
  # Named targets respect MACOSX_DEPLOYMENT_TARGET. Full LTO resolves the
  # cross-shard references that the Intel Mach-O backend cannot emit separately.
  MACOSX_DEPLOYMENT_TARGET=14.0 BLOOD_CPU=generic "${BLOOD:-blood}" build cfx \
    --target "$target" --emit cdylib --lto full --rt-prefix cfx_rt \
    --emit-header "$dir/CursorFX.h" -o "$dir/libCursorFX.dylib"
}

if [ "$1" = universal ]; then
  build_slice arm64
  build_slice x86_64
  cd .build/blood
  cmp arm64/CursorFX.h x86_64/CursorFX.h
  mkdir -p universal
  cp arm64/CursorFX.h universal/
  lipo -create arm64/libCursorFX.dylib x86_64/libCursorFX.dylib -output universal/libCursorFX.dylib
else
  build_slice "$1"
fi
